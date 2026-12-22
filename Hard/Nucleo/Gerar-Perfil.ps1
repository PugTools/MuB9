#requires -Version 5.1
# A saída é para homologação. Nunca substitui arquivos dos GameServers.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$server=Join-Path $root 'Server season 20.2-3'
$policy=Get-Content -LiteralPath "$root\Hard\regras.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$rc=$policy.reset
$limits=[int]::MaxValue
$dir=Join-Path $PSScriptRoot 'Homologacao'
$utf8=[Text.UTF8Encoding]::new($false)
function Assert-HardNumber($Value,[long]$Min,[long]$Max){
    if((($Value -isnot [int]) -and ($Value -isnot [long])) -or ($Value -lt $Min) -or ($Value -gt $Max)){throw 'Valor fora do contrato do núcleo'}
}
Assert-HardNumber $rc.nivel 1700 1700
Assert-HardNumber $rc.pontos 1 $limits
Assert-HardNumber $policy.servicos.atributoBase 0 $limits
Assert-HardNumber $policy.servicos.atributoPonto 0 $limits
if($policy.grandReset -ne $false){throw 'Grand Reset não está homologado'}
$prev=0
foreach($band in $rc.faixas){
    $expected=1L+$prev
    Assert-HardNumber $band.de $expected $expected
    Assert-HardNumber $band.zen 1 $limits
    if($null -eq $band.ate){ $prev=$limits } else {
        Assert-HardNumber $band.ate $expected ($limits-1)
        $prev=$band.ate
    }
}
if($prev -ne $limits -or !$rc.faixas.Count){throw 'Faixa final ilimitada ausente'}
$cmdFile='GameServerInfo - Command.dat'
$cp=[Text.Encoding]::GetEncoding(1252)
$approved=@('CommandPostSwitch','CommandPostBuySwitch','CommandPostSellSwitch','CommandWareSwitch')
$changes=@()
foreach($role in 'GameServer','GameServerCS'){
    $source=Join-Path $server "$role\DATA\$cmdFile"
    $raw=[IO.File]::ReadAllText($source,$cp)
    if($raw -match '(?im)^(?:.*?password|.*?serial|.*?login|.*?secret|.*?address)\s*='){throw 'Revisar arquivo privado antes de gerar o perfil'}
    $ci=[regex]::Matches($raw,'(?m)^(Command\w+Switch|Command(?:ReaddEnable|ResetAutoEnable|ResetEnable|MasterResetEnable|EnhanceResetEnable|MoneyEnable|AddPointAutoEnable|AddPointEnable|ChangeEnable|PKClearEnable)_AL[0-3])\s*=\s*([01])(?=\s*(?:;.*)?$)')
    $out=$raw
    $disabled=@{}
    foreach($match in $ci){
        $field=$match.Groups[1].Value
        if($field -in $approved -or $match.Groups[2].Value -eq '0'){continue}
        if($disabled.ContainsKey($field)){throw "Campo duplicado $field"}
        $disabled[$field]=$true
        $out=$out.Remove($match.Groups[2].Index,1).Insert($match.Groups[2].Index,'0')
        $changes+=[ordered]@{processo=$role;campo=$field;antes=1;depois=0}
    }
    foreach($name in 'Money','Change','Reset','MasterReset','EnhanceReset','AddPoint','PKClear','Make','SetMoney','ClearInvent'){
        if($out -notmatch "(?m)^Command$($name)Switch\s*=\s*0\s*$"){throw "Chave não protegida $name"}
    }
    $cm=[IO.File]::ReadAllText((Join-Path $server "$role\DATA\GameServerInfo - Common.dat"),$cp)
    if($cm -notmatch '(?m)^MasterSkillTreeMaxLevel\s*=\s*400\s*$' -or $cm -notmatch '(?m)^EnhanceSkillTreeMaxLevel\s*=\s*900\s*$'){throw 'Revisar limites da build'}
    foreach($tier in 0..3){if($cm -notmatch "(?m)^MaxStatPoint_AL$tier\s*=\s*65000\s*$"){throw 'Revisar limite de atributos'}}
    $dest=Join-Path $dir "$role\DATA"
    [void][IO.Directory]::CreateDirectory($dest)
    [IO.File]::WriteAllText((Join-Path $dest $cmdFile),$out,$cp)
}
[IO.File]::WriteAllText("$dir\comandos-alterados.json",(ConvertTo-Json -Depth 4 -InputObject @($changes)),$utf8)

# Os dois arquivos de diagnóstico ficam fora de Data. A indexação nativa não está comprovada.
$format=Get-Content -LiteralPath "$server\Data\Util\ResetTable.txt" -TotalCount 1
if(($format -split '\s+').Count -ne 14 -or $format -notmatch '^//MinReset\s+MaxReset' -or $format -notmatch 'Point_AL3'){throw 'Layout de tabela alterado'}
foreach($base in 0..1){
    $shift=1-$base
    $rows=foreach($band in $rc.faixas){
        $end=if($null -eq $band.ate){$limits}else{$band.ate}
        $v=@(($band.de-$shift),($end-$shift)) + (@($rc.nivel)*4) + (@($band.zen)*4) + (@($rc.pontos)*4)
        if($v.Count -ne 14){throw 'Layout inválido'}
        $v -join "`t"
    }
    [IO.File]::WriteAllLines("$dir\ResetTable-base$base.amostra",[string[]](@($format)+$rows+@('end')),[Text.Encoding]::ASCII)
}
# Apenas números validados do contrato central entram no Lua.
$cfg=@("return { level=$($rc.nivel), points=$($rc.pontos), maxStat=65000, baseCost=$($policy.servicos.atributoBase), perPoint=$($policy.servicos.atributoPonto),","  bands={")
foreach($band in $rc.faixas){$end=if($null -eq $band.ate){$limits}else{$band.ate}
    $cfg+="    {$($band.de),$end,$($band.zen)},"
}
$cfg+='  }, base={'
$classes=Get-Content -LiteralPath "$PSScriptRoot\classes.json" -Raw -Encoding UTF8 | ConvertFrom-Json
if($classes.Count -ne 15){throw 'Recriar catálogos de classe'}
foreach($c in $classes){
    Assert-HardNumber $c.id 0 14
    $stats=$c.forca,$c.agilidade,$c.vitalidade,$c.energia,$c.comando
    foreach($v in $stats){Assert-HardNumber $v 0 65000}
    $cfg+="    [$($c.id)]={"+($stats -join ',')+'},'
}
$cfg+='  }'
$cfg+='}'
[IO.File]::WriteAllLines("$dir\Regras.lua",[string[]]$cfg,[Text.Encoding]::ASCII)
"Homologação gerada com $($changes.Count) bloqueios nos dois perfis e $($rc.faixas.Count) faixas de reset. Nenhum perfil publicado."

