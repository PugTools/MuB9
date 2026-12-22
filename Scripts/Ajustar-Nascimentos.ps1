#requires -Version 5.1
# Prévia por padrão. A aplicação só troca o centro de sete elementos MONSTER deste pacote.
[CmdletBinding()]
param([switch]$Aplicar)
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
if($Aplicar){Assert-MundosParados}

# Ordens a partir de zero. O log conta as unidades de cada grupo, o XML conta elementos ativos.
$plano=@'
Mapa;Ordem;No;Classe;X;Y;NovoX;NovoY;Antes;Depois;Terreno;HashXML;HashTerreno
1;253;253;15;188;145;186;160;18;49;Terrain2.att;CE23B9D2F96FCED76A6E6182293965C4A9DAA0261DA030788E4708D1A020B071;73E665F3629D3EAFC6E9368D5B44370319936209C1BD281B6D2E31043792264F
7;283;283;48;221;158;224;156;29;49;Terrain8.att;D27C8762CED3AB924CE9E869C51CFCB865659C24CC05063913C3B3E5FA463044;451E58FC1F13B077FC28830228F2B389FEE7582C000A8F039F91517F3F6FF9D9
29;19;19;272;92;6;96;10;28;49;Terrain25.att;0618F1B10CA4FDDB7DFB62BB634B084F94D0374B44930E0BBFE8FF2B2F44B6DC;CCE6D272512B445AF12FE8504C5FA6FC36E8CEE22DB9575E985F13BE713D9020
37;58;57;353;225;86;229;83;20;49;Terrain38.att;5953A2D2C811E245F0488EB271FE307476C09EF659303D33B580F1356E5301F2;97594C2BC5B0A78EDFA56E458D4D1FF887D24016A7B1F9FDEF933A41E1C37773
138;49;49;912;194;196;188;201;33;49;Terrain139.att;A29779E9BFA17A964C8357B0DD9EBE91484AE7B360D8D7AEBDB3FEB856672B7E;C1354E93C8231A1938C3914BCBE13AF2CC54853835BC517B5586418EF5EC06EE
131;5;5;845;238;37;238;44;27;49;Terrain132.att;122ACE1406BD5C3A26B17C9ED20B231E74211EB6B7F21717142FFD9226636552;34A5B3F5591F3F8D1318F279130B4902DB47FBEFE14E1CDDDC07372EC03B6B81
143;216;120;963;83;173;69;174;28;42;Terrain144.att;D106D9128A44B9059141DE80088498625FCE28979833E92A965B0BB3051C9101;D5AAAB74C6922E1B9746EB14DA0D9C30CFE3365F82D82F7BA86EA4F23DBC9CF8
'@ | ConvertFrom-Csv -Delimiter ';'
function Get-DigestNascimentos([byte[]]$bytes){
    $sha=[Security.Cryptography.SHA256]::Create()
    try {return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}
    finally {$sha.Dispose()}
}
function Read-MapaXml([string]$texto){
    $doc=[xml]::new()
    $doc.XmlResolver=$null
    $doc.LoadXml($texto)
    return $doc
}
function Read-Referencia([string]$arquivo,[string]$hash){
    $bytes=[IO.File]::ReadAllBytes($arquivo)
    if((Get-DigestNascimentos $bytes) -ne $hash){throw "Referência alterada em $arquivo"}
    return Read-MapaXml ($utf8.GetString($bytes).TrimStart([char]0xFEFF))
}
$mapas=Read-Referencia "$data\Move\MapAttribute.xml" 'E70FF2E74416D797D8A5C21C73851FB14491FCF39D4BED5AA13D62ED3BE6880D'
$portoes=Read-Referencia "$data\Move\Gate.xml" 'F98FA53BC05476870E33F715B38D55A178BBFB834343EF7E0E4947433060CD9F'
$log=Get-Content -LiteralPath "$server\GameServer\LOG\2026-12-21.txt"
function Assert-AreaNascimentos($r,[int]$alcance){
    $id=[int]$r.Mapa
    $ref=$mapas.SelectNodes("/MapAttribute/Map[@MapNumber='$id']")
    if($ref.Count -ne 1 -or $ref[0].GetAttribute('FileName') -cne $r.Terreno){throw "Referência de terreno divergente no mapa $id"}
    $att=[IO.File]::ReadAllBytes("$data\Terrain\$($r.Terreno)")
    if($att.Length -ne 65539 -or (Get-DigestNascimentos $att) -ne $r.HashTerreno){throw "Terreno divergente no mapa $id"}
    $x=[int]$r.X; $y=[int]$r.Y; $nx=[int]$r.NovoX; $ny=[int]$r.NovoY
    foreach($coord in $x,$y,$nx,$ny){
        if($coord -lt 3 -or $coord -gt 252){throw "Janela fora do mapa $id"}
    }
    $dx=[Math]::Abs($nx-$x);$dy=[Math]::Abs($ny-$y)
    # Exceções locais para três corredores. O Range do próprio monstro é preservado.
    $limite=switch($id){131 {7} 138 {6} 143 {14} default {$alcance}}
    if([Math]::Max($dx,$dy) -gt $limite){throw "Deslocamento excessivo no mapa $id"}

    # Uma única busca, a partir do novo centro. A área deve incluir um portão de entrada
    # e chegar à vizinhança imediata do centro antigo sem dar a volta em uma parede.
    $origem=$nx+256*$ny
    if($att[3+$origem] -ne 0){throw "Centro bloqueado ou seguro no mapa $id"}
    $dist=[int[]]::new(65536)
    $fila=[Collections.Generic.Queue[int]]::new()
    $dist[$origem]=1
    $fila.Enqueue($origem)
    while($fila.Count){
        $n=$fila.Dequeue()
        foreach($v in ($n-1),($n+1),($n-256),($n+256)){
            if($v -lt 0 -or $v -ge 65536 -or $dist[$v] -or $att[$v+3] -gt 1 -or [Math]::Abs($v%256-$n%256) -gt 1){continue}
            $dist[$v]=$dist[$n]+1
            $fila.Enqueue($v)
        }
    }
    $acesso=$false
    foreach($g in $portoes.SelectNodes("//Gate[@Map='$id']")){
        $x0=[Math]::Min([int]$g.X,[int]$g.TX); $x1=[Math]::Max([int]$g.X,[int]$g.TX)
        $y0=[Math]::Min([int]$g.Y,[int]$g.TY); $y1=[Math]::Max([int]$g.Y,[int]$g.TY)
        if($x0 -le $nx+3 -and $x1 -ge $nx-3 -and $y0 -le $ny+3 -and $y1 -ge $ny-3){throw "Janela cruza um portão no mapa $id"}
        if($g.Flag -notin '0','2'){continue}
        for($j=$y0;$j -le $y1;$j++){
            for($i=$x0;$i -le $x1;$i++){
                if($dist[$i+256*$j]){$acesso=$true}
            }
        }
    }
    if(!$acesso){throw "Sem rota até um portão no mapa $id"}
    $curto=$false
    $antes=0; $depois=0
    for($j=-3;$j -le 3;$j++){
        for($i=-3;$i -le 3;$i++){
            $anterior=($x+$i)+256*($y+$j)
            $novo=$origem+$i+256*$j
            $interno=[Math]::Abs($i) -le 1 -and [Math]::Abs($j) -le 1
            if($att[$anterior+3] -eq 0 -and $dist[$anterior]){
                $antes++
                if($interno -and $dist[$anterior]-1 -le $dx+$dy+6){$curto=$true}
            }
            if($att[$novo+3] -eq 0 -and $dist[$novo]){$depois++}
            elseif($interno){throw "Núcleo de 3 por 3 bloqueado no mapa $id"}
        }
    }
    if(!$curto -or $antes -ne [int]$r.Antes -or $depois -ne [int]$r.Depois -or $depois -le $antes){
        throw "Revisar percurso e casas livres do mapa $id ($antes para $depois)"
    }
}

$pendentes=[Collections.Generic.List[object]]::new()
foreach($r in $plano){
    $id=[int]$r.Mapa
    $origens=@(Get-ChildItem -LiteralPath "$data\Monster\MonsterSetBase" -File -Filter ('{0:000} -*.xml' -f $id))
    if($origens.Count -ne 1 -or ($origens[0].Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Origem ambígua no mapa $id"}
    $path=$origens[0].FullName
    $bytes=[IO.File]::ReadAllBytes($path)
    $texto=$utf8.GetString($bytes)
    $doc=Read-MapaXml $texto
    $nodes=$doc.SelectNodes('/MonsterSetBase/*/Config')
    $idx=[int]$r.No
    $ordem=0
    for($i=0;$i -lt $idx;$i++){$ordem+=[Math]::Max(1,[int]$nodes[$i].GetAttribute('Quantity'))}
    $alvo=$nodes[$idx]
    if($alvo.ParentNode.Name -cne 'MONSTER' -or $alvo.HasAttribute('Quantity') -or $alvo.Class -ne $r.Classe -or $ordem -ne [int]$r.Ordem){
        throw "Registro de origem divergente no mapa $id"
    }
    $padrao="Location Error number:$ordem - Type:2 - MonsterClass:$($r.Classe) - Map:$id - Dis:$($alvo.Range) -"
    if(!($log -match $padrao)){throw "Falha sem evidência no mapa $id"}
    Assert-AreaNascimentos $r ([int]$alvo.Range)
    foreach($outro in $nodes){
        if([object]::ReferenceEquals($outro,$alvo) -or !$outro.HasAttribute('PositionX')){continue}
        if([int]$outro.PositionX -eq [int]$r.NovoX -and [int]$outro.PositionY -eq [int]$r.NovoY){throw "Centro ocupado no mapa $id"}
    }
    # Usar o nó que o XML ativou. Em Ignis há linhas Config comentadas antes do alvo.
    $atual=$alvo.OuterXml
    $alvo.SetAttribute('PositionX',$r.X)
    $alvo.SetAttribute('PositionY',$r.Y)
    $antes=$alvo.OuterXml
    $alvo.SetAttribute('PositionX',$r.NovoX)
    $alvo.SetAttribute('PositionY',$r.NovoY)
    $depois=$alvo.OuterXml
    if($atual -cnotin $antes,$depois -or [regex]::Matches($texto,[regex]::Escape($atual)).Count -ne 1){throw "Centro inesperado no mapa $id"}
    # A normalização inversa deve reproduzir todos os bytes do XML original, inclusive comentários.
    # Rodadas posteriores acertaram outras ordens. Aceitar somente o resultado exato, em modo de leitura.
    $segundaRodada=@{
        29='BE01F876D17D41796DECA1DD946A87F2CF9971F518A1D2C3617D8CE7D50F982F'
        131=@('C1BB4914696C86E68CEA159E27D9B688E01048BE478418843CBE31297DBEBEEA','6BD77C065B811CA47449EE57EC7F596F9F5EC666AD634395EF1B42A6340E868E')
        143=@('AF69727331D593815A23B011B1184A84D106AB055AFFB8C3CC1A87F4C472A4F9','6D8A57A265D434231C056DB3BB1B778C49D19E6B8326B65D3ABCF8596FDF59C2')
    }
    $complemento=($atual -ceq $depois -and $segundaRodada.ContainsKey($id) -and $segundaRodada[$id] -contains (Get-DigestNascimentos $bytes))
    if(!$complemento -and (Get-DigestNascimentos ($utf8.GetBytes($texto.Replace($atual,$antes)))) -ne $r.HashXML){throw "Arquivo alterado fora do plano no mapa $id"}
    $estado='Já aplicado'
    if($atual -ceq $antes){
        $novo=$utf8.GetBytes($texto.Replace($atual,$depois))
        $pendentes.Add([pscustomobject]@{Path=$path;Antes=$bytes;Depois=$novo;Origem=$r.HashXML;Destino=(Get-DigestNascimentos $novo)})
        $estado='Proposto'
    }
    [pscustomobject]@{Mapa=$id;Ordem=$ordem;Classe=$r.Classe;De="$($r.X),$($r.Y)";Para="$($r.NovoX),$($r.NovoY)";Livres="$($r.Antes) -> $($r.Depois)";Etapa=$estado}
}
if(!$Aplicar){"Prévia concluída. $($pendentes.Count) arquivo(s) pendente(s).";return}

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
