#requires -Version 5.1
$ErrorActionPreference='Stop'
$data=Join-Path (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))) 'Server season 20.2-3\Data'
$f="$data\Monster\MonsterSetBase\034 - Crywolf.xml"
if((Get-FileHash -LiteralPath $f).Hash -ne 'C39597AFFC45E210F2DF36B53DE8C4652F1F71F69780AD45FD1CCA66D38F97AE'){throw 'Origem mudou'}
$utf=[Text.UTF8Encoding]::new($false,$true)
$text=[IO.File]::ReadAllText($f,$utf)
$nodes=([xml]$text).SelectNodes('//Config')
$ms=[regex]::Matches($text,'<Config [^>]+/>')
if($ms.Count -ne 188 -or $nodes.Count -ne 188){throw 'Quantidade'}
$ids=16,17,18,19,21,22,27,44,52,66,74,78,91,104,110,118,125,156,163,165,166,167,175,176,183,186
if(([xml]$text).SelectNodes('//MONSTER/Config').Count -ne 174){throw 'MONSTER'}
$attr=Select-String -LiteralPath "$data\Move\MapAttribute.xml" -Pattern 'MapNumber="(33|34)"'
$attr.Line
"Terreno base presente: $(Test-Path -LiteralPath "$data\Terrain\Terrain35.att")"
$hashes=@{'35_PEACE'='CC1C32D2FF304C136986EE771BFF5DC19BFAA5F97CD7D20D6A1E1FE34B87ED27';'35_OCCUPIED'='D05A9932A9DC3EACF4406A2FB5060FD59F30E30D46E124A67A344DC3B1CB6BA8';'35_WAR'='1526184C1FFA3508E561B548205478ED272B7A64F048853859C79C2D90C007C4';'34'='149AAC36C898BF2221896A4A015E37D7548E127D3ED8F0DB2AB23363B6FD9501'}
foreach($k in $hashes.Keys){
 $att="$data\Terrain\Terrain$k.att"
 if((Get-FileHash -LiteralPath $att).Hash -ne $hashes[$k]){throw 'Terreno mudou'}
 $cells=[IO.File]::ReadAllBytes($att)

 $livres=0
 foreach($id in $ids){
   $x=[int]$nodes[$id].PositionX;$y=[int]$nodes[$id].PositionY
   for($j=$y-3;$j -le $y+3;$j++){for($i=$x-3;$i -le $x+3;$i++){
     if($cells[3+$i+256*$j] -eq 0){$livres++}
   }}
 }
 "Terrain$k - $livres/1274 livres"
}
