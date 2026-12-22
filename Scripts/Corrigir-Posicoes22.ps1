#requires -Version 5.1
# Prévia por padrão. O lote da noite utiliza os XML que já incluem os ajustes da manhã.
[CmdletBinding()]
param([switch]$Aplicar,[switch]$SegundaPartida,[switch]$PartidaNoite)
if($SegundaPartida -and $PartidaNoite){throw 'Selecione um lote por vez.'}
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
$primeira=@'
Mapa;Ordem;No;Classe;Alcance;Elemento;X;Y;NovoX;NovoY;Antes;Depois;Nucleo;Passos;Terreno;HashXML;HashTerreno
24;10;10;147;30;0;60;9;49;15;28;49;6;17;Terrain25.att;1A953E7D56FC95D7683BEA0E4AFE6863A8AA06563AC46F65AA42483360D35354;CCE6D272512B445AF12FE8504C5FA6FC36E8CEE22DB9575E985F13BE713D9020
56;139;139;557;30;0;123;22;126;22;28;43;6;3;Terrain57.att;3A1621C568839584437CFFCEE915735AF98EFC9FD5D43A213B1116A244EE0A65;746A9032F5D79068009C2325F5DB9AF003A3ED1DE2E69C358D648A561ECEC715
126;121;22;811;6;4;168;21;169;27;21;27;6;7;Terrain124.att;9F05ADBBAA2945C9E07F61102BD3144D1F7247EDA886AEA997D5B87160E07868;0F86C20D7BBC557A27C2AB7346EC82020B274B2DFC8626732BDA529529225991
128;93;93;832;4;5;93;73;97;71;28;45;7;6;Terrain129.att;FCBB5BB33574DB149EC4E75D6F97F62624F08E798A811BA8CBD37DBB525CE857;F128538488EA3F8A4849698973C9B7688284CD860690F1A575E7A4110ECFCA5E
131;11;11;845;4;3;220;58;223;58;24;34;6;3;Terrain132.att;7E55A3ACB814AF416B96C52995C09633AD5EC76F476EF8786B7DB4F3969C06D4;34A5B3F5591F3F8D1318F279130B4902DB47FBEFE14E1CDDDC07372EC03B6B81
131;261;261;846;4;5;55;227;57;230;24;33;6;5;Terrain132.att;7E55A3ACB814AF416B96C52995C09633AD5EC76F476EF8786B7DB4F3969C06D4;34A5B3F5591F3F8D1318F279130B4902DB47FBEFE14E1CDDDC07372EC03B6B81
132;333;333;861;10;1;63;6;62;10;28;34;6;5;Terrain133.att;150568517F149BE4032837BDAF5A7E38C6F7B9275B31FDEA35E06CA1B86E2AFB;123FC2638F1E96F3307A49177A44A85E18F07CCC320BE36F62701662555EED00
137;263;144;905;4;1;072;131;072;135;15;19;6;4;Terrain138.att;4CC6DE8F82CD39370824855BF83093F295D8E80750EA3A63B1C08CAD8F936EDE;689AA15371207AC9963C8A4D7DD3DFDAD4AF1BF2FB4A5F23B4590B34A397A67A
143;344;248;965;5;1;83;173;88;174;28;28;6;6;Terrain144.att;87367E2429AC7F27AAD7873709EAAB73F46982A278AF460A500EB04DE7C7F37C;D5AAAB74C6922E1B9746EB14DA0D9C30CFE3365F82D82F7BA86EA4F23DBC9CF8
'@ | ConvertFrom-Csv -Delimiter ';'
$segunda=@'
Mapa;Ordem;No;Classe;Alcance;Elemento;X;Y;NovoX;NovoY;Antes;Depois;Nucleo;Passos;Terreno;HashXML;HashTerreno;HashFinal
125;121;22;811;6;3;168;21;169;27;21;27;6;7;Terrain124.att;A9DEA3F28E887ED2D6E9E376E3611916C710895797C8A54B3F116FFD8625EB9A;0F86C20D7BBC557A27C2AB7346EC82020B274B2DFC8626732BDA529529225991;C25A40B92DD29E69879087E342C2D59AE8DD16B9AD41BA22B66F52262981F70B
128;236;236;833;4;3;55;218;59;214;28;45;8;8;Terrain129.att;B97F82B6702FF6C986E8CD125DFD7493D4D65E85C6EC557DB0D7DFF216F74E69;F128538488EA3F8A4849698973C9B7688284CD860690F1A575E7A4110ECFCA5E;F3A20131CF835834DC78CCB2FE508ACF66A331A734BFACB35A8CF4C6F96C7723
132;334;334;859;10;1;63;6;66;8;28;30;6;5;Terrain133.att;CAA0011A38AC97439D9C68DA8FC4CB241B1429C75A1B876986FEB5ED3A77AC61;123FC2638F1E96F3307A49177A44A85E18F07CCC320BE36F62701662555EED00;9A8D5C806BB6FEB774F089367AFB631E7461F47543F323318FBD7239F74D4427
136;135;114;897;5;1;137;121;143;124;14;28;6;9;Terrain137.att;9F58F80DF2003DCBE2BD2803D2CF90C8C31B472A9A7E2880ED41DFF67A439E17;17603F346DFCD83F4290E44819B98787CA074FFC09CD404D2E4DE4B5978DB109;3F0DB86043CB08E837923FDD0C7A38ECA3921BACE8EF445E7A818C46C68C5084
143;297;201;964;5;1;181;74;180;70;30;31;7;5;Terrain144.att;AF69727331D593815A23B011B1184A84D106AB055AFFB8C3CC1A87F4C472A4F9;D5AAAB74C6922E1B9746EB14DA0D9C30CFE3365F82D82F7BA86EA4F23DBC9CF8;6D8A57A265D434231C056DB3BB1B778C49D19E6B8326B65D3ABCF8596FDF59C2
'@ | ConvertFrom-Csv -Delimiter ';'
$noite=@'
Mapa;Ordem;No;Classe;Alcance;Elemento;X;Y;NovoX;NovoY;Antes;Depois;Nucleo;Passos;Terreno;HashXML;HashTerreno;HashFinal
26;18;18;186;30;0;92;6;95;10;28;47;6;7;Terrain25.att;4AD5471838BC606ED96A4DB6D9B18BEADFABF1CB50660823EC37DE057AC68DCA;CCE6D272512B445AF12FE8504C5FA6FC36E8CEE22DB9575E985F13BE713D9020;6B08AB9CAB9134C0212FC8544CD85A897CF3D610B360F8C3A2CB464B8CD6D30E
29;11;11;271;30;0;60;9;55;12;28;46;6;8;Terrain25.att;AE3BB54076EA7E21E3C882C1A5A748682723088ACAE358ABED43EFE46AABECA5;CCE6D272512B445AF12FE8504C5FA6FC36E8CEE22DB9575E985F13BE713D9020;BE01F876D17D41796DECA1DD946A87F2CF9971F518A1D2C3617D8CE7D50F982F
131;46;46;845;4;3;199;118;202;119;28;38;6;4;Terrain132.att;C1BB4914696C86E68CEA159E27D9B688E01048BE478418843CBE31297DBEBEEA;34A5B3F5591F3F8D1318F279130B4902DB47FBEFE14E1CDDDC07372EC03B6B81;6BD77C065B811CA47449EE57EC7F596F9F5EC666AD634395EF1B42A6340E868E
135;80;58;892;5;6;081;073;082;076;27;40;8;4;Terrain136.att;705AD717F68946E040822EE72E608FD25EB826BCDDCF03A7DE6CC9FE7FE911BD;8EF0B5E32CAFF67A687B3CC0A5E6E1B50195276481A36B79671583DE5CE98F0A;36659FCA1BCEE626F2D7F144C3CF31FEAE9E8919EE3D516195DB72FCE965A020
'@ | ConvertFrom-Csv -Delimiter ';'
$plano=if($PartidaNoite){$noite}elseif($SegundaPartida){$segunda}else{$primeira}
$hora=if($SegundaPartida){'08:27:01'}else{'08:21:09'}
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
$log=Get-Content -LiteralPath "$server\GameServer\LOG\2026-12-22.txt"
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
    # Única exceção de deslocamento autorizada. O corredor de 136/135 tem
    # duas casas de largura. O centro 143,124 fica a 6 por 3 do original,
    # no mesmo trajeto livre. Range=5, classe e elemento continuam intactos.
    $limite=$alcance
    if($SegundaPartida -and $id -eq 136 -and $r.Ordem -eq '135' -and $r.Classe -eq '897' -and
        $alcance -eq 5 -and $x -eq 137 -and $y -eq 121 -and $nx -eq 143 -and $ny -eq 124){$limite=6}
    if([Math]::Max($dx,$dy) -gt $limite){throw "Deslocamento excessivo no mapa $id"}
    # Caminho mínimo no mesmo corredor, sem diagonal, sem atravessar zonas seguras.
    $passos=[int]$r.Passos
    if($dx+$dy -ne $passos){throw "Percurso diferente do previsto no mapa $id"}
    $sinalX=[Math]::Sign($nx-$x);$sinalY=[Math]::Sign($ny-$y)
    $livre=[bool[]]::new(($dx+1)*($dy+1))
    for($j=0;$j -le $dy;$j++){
        for($i=0;$i -le $dx;$i++){
            $k=$i+($dx+1)*$j
            if($att[3+$x+$sinalX*$i+256*($y+$sinalY*$j)] -ne 0){continue}
            $livre[$k]=$k -eq 0 -or ($i -gt 0 -and $livre[$k-1]) -or ($j -gt 0 -and $livre[$k-$dx-1])
        }
    }
    if(!$livre[-1]){throw "Caminho local interrompido no mapa $id"}
    # O trajeto até um portão legítimo pode passar pela zona segura de chegada.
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
    $nucleo=0
    $antes=0; $depois=0
    for($j=-3;$j -le 3;$j++){
        for($i=-3;$i -le 3;$i++){
            $anterior=($x+$i)+256*($y+$j)
            $novo=$origem+$i+256*$j
            $interno=[Math]::Abs($i) -le 1 -and [Math]::Abs($j) -le 1
            if($att[$anterior+3] -eq 0 -and $dist[$anterior]){
                $antes++
                if($interno){$nucleo++}
            }
            if($att[$novo+3] -eq 0 -and $dist[$novo]){$depois++}
            elseif($interno){throw "Núcleo de 3 por 3 bloqueado no mapa $id"}
        }
    }
    # No mapa 143 o corredor tem quatro casas de largura. Removemos a coincidência
    # de dois centros e liberamos o núcleo, mantendo as 28 casas do entorno maior.
    if($nucleo -ne [int]$r.Nucleo -or $nucleo -ge 9 -or $antes -ne [int]$r.Antes -or
       $depois -ne [int]$r.Depois -or $depois -lt $antes -or ($depois -eq $antes -and $id -ne 143)){
        throw "Revisar percurso e casas livres do mapa $id ($antes para $depois)"
    }
}

# Agrupar as duas linhas de Scorched Canyon para editar o arquivo uma única vez.
# A normalização inversa confere todos os bytes da versão que já inclui os sete ajustes anteriores.
$pendentes=[Collections.Generic.List[object]]::new()
foreach($grupo in ($plano|Group-Object -Property Mapa)){
    $id=[int]$grupo.Name
    $origens=@(Get-ChildItem -LiteralPath "$data\Monster\MonsterSetBase" -File -Filter ('{0:000} -*.xml' -f $id))
    if($origens.Count -ne 1 -or ($origens[0].Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Origem ambígua no mapa $id"}
    $path=$origens[0].FullName
    $bytes=[IO.File]::ReadAllBytes($path)
    $texto=$utf8.GetString($bytes)
    $doc=Read-MapaXml $texto
    $nodes=$doc.SelectNodes('/MonsterSetBase/*/Config')
    $normalizado=$texto
    $destino=$texto
    $hash=$grupo.Group[0].HashXML
    foreach($r in $grupo.Group){
        $idx=[int]$r.No
        $ordem=0
        for($i=0;$i -lt $idx;$i++){$ordem+=[Math]::Max(1,[int]$nodes[$i].GetAttribute('Quantity'))}
        $alvo=$nodes[$idx]
        if($r.HashXML -cne $hash -or $alvo.ParentNode.Name -cne 'MONSTER' -or $alvo.HasAttribute('Quantity') -or
            $alvo.Class -ne $r.Classe -or $alvo.Range -ne $r.Alcance -or $alvo.Element -ne $r.Elemento -or
            $ordem -ne [int]$r.Ordem){throw "Registro de origem divergente no mapa $id, ordem $ordem"}
        # Os X/Y e a direção do log são os sorteados nesta tentativa. A âncora vem do XML.
        if($PartidaNoite){$hora=if($id -in 26,29){'18:42:37'}else{'18:42:38'}}
        $padrao="^$hora .*Location Error number:$ordem - Type:2 - MonsterClass:$($r.Classe) - Map:$id - Dis:$($r.Alcance) - .* - Element:$($r.Elemento)\s*$"
        if(@($log -match $padrao).Count -ne 1){throw "Falha sem evidência única no mapa $id, ordem $ordem"}
        Assert-AreaNascimentos $r ([int]$alvo.Range)
        $nx=[int]$r.NovoX;$ny=[int]$r.NovoY
        foreach($outro in $nodes){
            if([object]::ReferenceEquals($outro,$alvo)){continue}
            if($outro.HasAttribute('PositionX')){
                if([Math]::Abs([int]$outro.PositionX-$nx) -le 3 -and [Math]::Abs([int]$outro.PositionY-$ny) -le 3){
                    throw "Janela com outro centro no mapa $id, ordem $ordem"
                }
            }elseif($outro.HasAttribute('BeginPosX')){
                $a=[Math]::Min([int]$outro.BeginPosX,[int]$outro.EndPosX)
                $b=[Math]::Max([int]$outro.BeginPosX,[int]$outro.EndPosX)
                $c=[Math]::Min([int]$outro.BeginPosY,[int]$outro.EndPosY)
                $d=[Math]::Max([int]$outro.BeginPosY,[int]$outro.EndPosY)
                if($a -le $nx+3 -and $b -ge $nx-3 -and $c -le $ny+3 -and $d -ge $ny-3){
                    throw "Interseção com grupo no mapa $id, ordem $ordem"
                }
            }else{throw "Formato espacial desconhecido no mapa $id"}
        }
        $atual=$alvo.OuterXml
        $alvo.SetAttribute('PositionX',$r.X)
        $alvo.SetAttribute('PositionY',$r.Y)
        $antes=$alvo.OuterXml
        $alvo.SetAttribute('PositionX',$r.NovoX)
        $alvo.SetAttribute('PositionY',$r.NovoY)
        $depois=$alvo.OuterXml
        if($atual -cnotin $antes,$depois -or [regex]::Matches($texto,[regex]::Escape($atual)).Count -ne 1){
            throw "Centro inesperado no mapa $id, ordem $ordem"
        }
        $normalizado=$normalizado.Replace($atual,$antes)
        $destino=$destino.Replace($atual,$depois)
        $estado=if($atual -ceq $antes){'Proposto'}else{'Já aplicado'}
        [pscustomobject]@{Mapa=$id;Ordem=$ordem;Classe=$r.Classe;De="$($r.X),$($r.Y)";
            Para="$($r.NovoX),$($r.NovoY)";Livres="$($r.Antes) -> $($r.Depois)";Nucleo="$($r.Nucleo) -> 9";Etapa=$estado}
    }
    if((Get-DigestNascimentos ($utf8.GetBytes($normalizado))) -ne $hash){
        # Versões posteriores exatas só são admitidas em conferência, sem regravação.
        $posterior=@(($segunda+$noite)|Where-Object {[int]$_.Mapa -eq $id})
        if($SegundaPartida -or $PartidaNoite -or $posterior.Count -ne 1 -or $destino -cne $texto -or
            (Get-DigestNascimentos $bytes) -cne $posterior[0].HashFinal){
            throw "Arquivo alterado fora do plano no mapa $id"
        }
    }
    if(($SegundaPartida -or $PartidaNoite) -and (Get-DigestNascimentos ($utf8.GetBytes($destino))) -cne $grupo.Group[0].HashFinal){
        throw "O resultado difere do hash previsto para o mapa $id"
    }
    if($destino -cne $texto){
        $novo=$utf8.GetBytes($destino)
        $pendentes.Add([pscustomobject]@{Path=$path;Antes=$bytes;Depois=$novo;Origem=(Get-DigestNascimentos $bytes);Destino=(Get-DigestNascimentos $novo)})
    }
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

