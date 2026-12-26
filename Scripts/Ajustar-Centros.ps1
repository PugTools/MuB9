#requires -Version 5.1
# Dois lotes em sequência. Primeiro os centros, depois -Corredores.
# O modo de aplicação aceita apenas os hashes exatos de cada prévia.
[CmdletBinding()]
param([switch]$Aplicar,[switch]$Detalhar,[switch]$Corredores,[switch]$ConferirAtual)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$server=Join-Path (Split-Path -Parent $PSScriptRoot) 'Server season 20.2-3'
$data=Join-Path $server 'Data'
$utf8=[Text.UTF8Encoding]::new($false,$true)
function Assert-MundosParados {
    foreach($nome in 'GameServer','GameServerCS'){
        if([Diagnostics.Process]::GetProcessesByName($nome).Length -gt 0){
            throw "Mundo ativo ($nome). A aplicação requer os dois mundos parados."
        }
    }
}
if($ConferirAtual -and $Aplicar){throw 'Selecione uma única ação.'}
if($Aplicar){Assert-MundosParados}
$final='1D2AB91046268DCD495C97ED078ACE92E91205BFFD9B1F1E6B8796B8B298C6C8'
$verificados=0

function Get-DigestNascimentos([byte[]]$bytes){
    $sha=[Security.Cryptography.SHA256]::Create()
    try {return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}
    finally {$sha.Dispose()}
}

Add-Type -Path "$PSScriptRoot\Centros.cs" -ReferencedAssemblies 'System.Xml','System','System.Core'
function Read-TerrenoXml([string]$xml){
    $doc=[xml]::new()
    $doc.XmlResolver=$null
    $doc.LoadXml($xml.TrimStart([char]65279))
    return $doc
}
$attrs=Read-TerrenoXml ([IO.File]::ReadAllText("$data\Move\MapAttribute.xml"))
$gates=Read-TerrenoXml ([IO.File]::ReadAllText("$data\Move\Gate.xml"))
$pasta="$data\Monster\MonsterSetBase"
# Configurações de dezembro com falha tipo 2. Excluir classes de armadilha,
# especiais e chefes. O mapa 124 tem duas variantes no pacote.
$ids=1,2,4,7,24,25,26,27,28,29,31,33,34,36,37,38,56,118,122,123,124,125,126,127,128,129,130,131,132,134,135,136,137,138,141,143
$comum=@{}
foreach($linha in [IO.File]::ReadLines("$data\Monster\Monster.xml")){
    if($linha -match '<Monster Index="(\d+)" Type="0" Name="([^"]+)".+? RegenTime="(\d+)"'){
        $classe=[int]$Matches[1];$nome=$Matches[2];$regen=[int]$Matches[3]
        if($regen -gt 0 -and $regen -le 30 -and $nome -notmatch 'Trap|Statue|Gate|Altar|Tower|Barrier|Wall|Crystal|Cannon|Turret|Switch|Object'){
            $comum[$classe]=$nome
        }
    }
}
$pendentes=[Collections.Generic.List[object]]::new()
$todos=[Collections.Generic.List[object]]::new()
$versao=[Collections.Generic.List[string]]::new()
$bloqueios=0;$lidos=0
foreach($id in $ids){
    $arqs=@(Get-ChildItem -LiteralPath $pasta -File -Filter ('{0:000} -*.xml' -f $id))
    if($arqs.Count -ne $(if($id -eq 124){2}else{1})){throw "Mapa ambíguo $id"}
    $ref=$attrs.SelectNodes("/MapAttribute/Map[@MapNumber='$id']")
    if($ref.Count -ne 1 -or $ref[0].FileName -notmatch '^Terrain\d+\.att$'){throw "Terreno desconhecido $id"}
    $att=[IO.File]::ReadAllBytes("$data\Terrain\$($ref[0].FileName)")
    foreach($f in $arqs){
        if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Caminho redirecionado.'}
        $bytes=[IO.File]::ReadAllBytes($f.FullName)
        $versao.Add((Get-DigestNascimentos $bytes))
        $txt=$utf8.GetString($bytes)
        $xml=Read-TerrenoXml $txt
        $nodes=$xml.SelectNodes('/MonsterSetBase/*/Config')
        $geo=[B9.Centros]::new($att,$gates.SelectNodes("//Gate[@Map='$id']"),$nodes)
        if($ConferirAtual){
            foreach($marca in $xml.SelectNodes('/MonsterSetBase/SPOT/comment()')){
                if($marca.Value -notmatch '^ B9 origem (\d+) em (\d+),(\d+) $'){continue}
                $x=[int]$Matches[2];$y=[int]$Matches[3]
                $spot=$marca.PreviousSibling
                if($spot.Name -ne 'Config' -or [int]$spot.Quantity -ne 1){throw "Spot unitário ausente em $id"}
                $a=[int]$spot.BeginPosX;$b=[int]$spot.BeginPosY;$c=[int]$spot.EndPosX;$d=[int]$spot.EndPosY
                $livres=$geo.Area($x,$y,0)
                if($a -gt $x -or $c -lt $x -or $b -gt $y -or $d -lt $y -or $a -ge $c -or $b -ge $d -or $livres -ne 1){throw "Centro fora da área em $id"}
                for($j=$b;$j -le $d;$j++){for($i=$a;$i -le $c;$i++){
                    if($geo.Area($i,$j,0) -ne 1){throw "Casa bloqueada no mapa $id em $i,$j"}
                }}
                $verificados++
            }
            continue
        }
        $tags=@([regex]::Matches($txt,'(?s)<!--.*?-->|<Config\s+[^>]*?/>' ) | Where-Object {$_.Value.StartsWith('<Config')})
        if($tags.Count -ne $nodes.Count){throw "Revisar a estrutura de $($f.Name)"}
        $inserir=[Collections.Generic.List[string]]::new()
        $ordem=0;$saida=[Text.StringBuilder]::new();$inicio=0
        for($i=0;$i -lt $nodes.Count;$i++){
            $n=$nodes[$i];$cl=[int]$n.Class
            $num=$ordem
            $ordem+=[Math]::Max(1,[int]$n.GetAttribute('Quantity'))
            if($n.ParentNode.Name -cne 'MONSTER' -or !$comum.ContainsKey($cl) -or [int]$n.Range -lt 1 -or $n.HasAttribute('Quantity')){continue}
            $x=[int]$n.PositionX;$y=[int]$n.PositionY
            $lidos++
            if($Corredores){
                $r=$geo.Retangulo($x,$y)
                if(!$r){continue}
                if($n.Attributes.Count -ne 6 -or !$n.HasAttribute('Element') -or !$n.HasAttribute('Direction')){throw "Atributos inesperados em $id/$num"}
                $spot=$xml.SelectSingleNode('/MonsterSetBase/SPOT')
                if(!$spot -or $xml.SelectNodes('/MonsterSetBase/SPOT').Count -ne 1){throw "Sem seção SPOT em $id"}
                $tag=$tags[$i]
                $novo='<Config Class="{0}" Range="{1}" BeginPosX="{2}" BeginPosY="{3}" EndPosX="{4}" EndPosY="{5}" Direction="{6}" Quantity="1" Element="{7}" />' -f $n.Class,$n.Range,$r[0],$r[1],$r[2],$r[3],$n.Direction,$n.Element
                $marcador="<!-- B9 origem $num em $x,$y -->"
                $inserir.Add("$novo $marcador")
                $filho=(Read-TerrenoXml $novo).DocumentElement
                [void]$spot.AppendChild($xml.ImportNode($filho,$true))
                [void]$spot.AppendChild($xml.CreateComment(" B9 origem $num em $x,$y "))
                $comentario=" B9 spot unitario $num "
                [void]$n.ParentNode.ReplaceChild($xml.CreateComment($comentario),$n)
                [void]$saida.Append($txt,$inicio,$tag.Index-$inicio).Append("<!--$comentario-->")
                $inicio=$tag.Index+$tag.Length
                $todos.Add([pscustomobject]@{Map=$id;Ordem=$num;Classe=$cl;Mob=$comum[$cl];De="$x,$y";Para="$($r[0]),$($r[1])-$($r[2]),$($r[3])";Antes=$r[4];Parede=0})
                continue
            }
            $m=$geo.Sugerir($x,$y,[int]$n.Range)
            if(!$m){
                if($att[3+$x+256*$y] -ne 0){$bloqueios++;Write-Warning "Centro pendente $id/$num $($comum[$cl]) em $x,$y"}
                continue
            }
            $tag=$tags[$i]
            $nx=$m[0].ToString('D'+$n.PositionX.Length);$ny=$m[1].ToString('D'+$n.PositionY.Length)
            $novo=$tag.Value.Replace(('PositionX="{0}"' -f $n.PositionX),('PositionX="{0}"' -f $nx)).Replace(('PositionY="{0}"' -f $n.PositionY),('PositionY="{0}"' -f $ny))
            $n.SetAttribute('PositionX',$nx);$n.SetAttribute('PositionY',$ny)
            [void]$saida.Append($txt,$inicio,$tag.Index-$inicio).Append($novo)
            $inicio=$tag.Index+$tag.Length
            $todos.Add([pscustomobject]@{Map=$id;Ordem=$num;Classe=$cl;Mob=$comum[$cl];De="$x,$y";Para="$nx,$ny";Antes=$m[2];Depois=$m[3];Miolo=$m[5];Parede=$m[6]})
        }
        if(!$inicio){continue}
        $novoTexto=$saida.Append($txt.Substring($inicio)).ToString()
        if($Corredores){
            $fecho=$novoTexto.IndexOf('</SPOT>')
            if($fecho -lt 0){throw "Sem fechamento de SPOT em $id"}
            $nl=if($txt.Contains("`r`n")){"`r`n"}else{"`n"}
            $novoTexto=$novoTexto.Insert($fecho,"`t"+($inserir -join "$nl`t`t")+"$nl`t")
        }
        if((Read-TerrenoXml $novoTexto).OuterXml -cne $xml.OuterXml){throw "Mudança fora das coordenadas em $id"}
        $novo=$utf8.GetBytes($novoTexto)
        $pendentes.Add([pscustomobject]@{Path=$f.FullName;Antes=$bytes;Depois=$novo;Origem=(Get-DigestNascimentos $bytes);Destino=(Get-DigestNascimentos $novo)})
    }
}
if($Detalhar){$todos}
$instalado=Get-DigestNascimentos ($utf8.GetBytes(($versao -join '|')))
if($ConferirAtual){
    if($verificados -ne 325 -or $instalado -ne $final){throw 'Plano de nascimento divergente da edição verificada.'}
    "Conferidos $($versao.Count) arquivos e $verificados spots unitários em $($ids.Count) mapas."
    return
}
if($instalado -eq $final){"Os dois lotes já estão aplicados.";return}
if(!$Corredores -and $instalado -eq '08802E117717E3BF1EB52AC810C88DC8718E645350DF0A5754C7127626536AF7'){"Os centros já estão aplicados. Falta o lote -Corredores.";return}
$assinatura=Get-DigestNascimentos ($utf8.GetBytes((($pendentes | ForEach-Object {$_.Origem+$_.Destino}) -join '|')))
[pscustomobject]@{Lidos=$lidos;Mapas=@($todos|ForEach-Object Map|Sort-Object -Unique).Count;Arquivos=$pendentes.Count;Ajustes=$todos.Count;
    Bloqueados=@($todos|Where-Object Parede).Count;Restantes=$bloqueios;Plano=$assinatura;Versao=$instalado}
if(!$Aplicar){return}
$esperado=if($Corredores){'E5033C9C7D687BAEB6F69C1D4238342D1FDF18F8C841A6FCECB54CC59CC4AD05'}else{'B33993DC8254EB2962A7AFEC2C2ED785D3A9045988A211F7772AE5F9EF708440'}
if($assinatura -ne $esperado){throw 'Plano diferente da revisão. Nada gravado.'}

function Set-CentroNascimentos([string]$arquivo,[byte[]]$bytes,[string]$origem,[string]$destino){
    $tmp=Join-Path ([IO.Path]::GetDirectoryName($arquivo)) ([Guid]::NewGuid().ToString('N')+'.tmp')
    try {
        [IO.File]::WriteAllBytes($tmp,$bytes)
        if((Get-FileHash -LiteralPath $tmp).Hash -ne $destino -or (Get-FileHash -LiteralPath $arquivo).Hash -ne $origem){throw "Escrita concorrente ou incompleta em $arquivo"}
        Assert-MundosParados
        [IO.File]::Replace($tmp,$arquivo,[NullString]::Value)
    } finally {
        if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}
    }
}
$gravados=[Collections.Generic.Stack[object]]::new()
try {
    foreach($item in $pendentes){
        Set-CentroNascimentos $item.Path $item.Depois $item.Origem $item.Destino
        $gravados.Push($item)
        if((Get-FileHash -LiteralPath $item.Path).Hash -ne $item.Destino){throw "Gravação divergente em $($item.Path)"}
    }
} catch {
    $falha=$_
    while($gravados.Count){
        $item=$gravados.Pop()
        try {Set-CentroNascimentos $item.Path $item.Antes $item.Destino $item.Origem}
        catch {Write-Warning "Reversão interrompida em $($item.Path). $($_.Exception.Message)"}
    }
    throw $falha
}
"Aplicação concluída. $($pendentes.Count) arquivo(s) atualizado(s)."