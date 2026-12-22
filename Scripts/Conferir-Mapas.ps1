#requires -Version 5.1
param([switch]$Registrar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$s=Join-Path $root 'Server season 20.2-3'
$base=Join-Path $s 'Data\Monster\MonsterSetBase'
function Ler-Identidades($f){
 $doc=[xml][IO.File]::ReadAllText($f)
 $doc.SelectNodes('//Config') | ForEach-Object {
  foreach($key in 'BeginPosX','BeginPosY','EndPosX','EndPosY','PositionX','PositionY'){
   if($_.ParentNode.Name -in 'SPOT','MONSTER'){$_.RemoveAttribute($key)}
  }
  $_.ParentNode.Name+' '+$_.OuterXml
 }
}
$processos=Get-Process -Name GameServer
$gs=$processos|Where-Object Path -eq "$s\GameServer\GameServer.exe"
if(!$gs -or $gs.MainWindowTitle -notmatch 'MonsterCount\s*:\s*(\d+)/(\d+)' -or [int]$Matches[1] -eq 0){throw 'Aguarde a inicializacao do GameServer'}
$mobs=[int]$Matches[1]
$max=[int]$Matches[2]
$inicio=$gs.StartTime
$tag=$inicio.ToString('yyyy-MM-dd')
$hora=$inicio.ToString('HH:mm:ss')
$log=Get-Content -LiteralPath "$s\GameServer\LOG\$tag.txt" |Where-Object {$_.Length -ge 8 -and $_.Substring(0,8) -ge $hora}
$join=Get-Content -LiteralPath "$s\JoinServer\LOG\$tag.txt" |Where-Object {$_.Length -ge 8 -and $_.Substring(0,8) -ge $hora -and $_ -match 'ServerInfo .+\(55901\)'}
if(!$join -or !($log -match 'Connected to DataServer successfully')){throw 'Sem registro de conexao do mundo no log do dia de inicio'}
$result=foreach($id in 6,122,142){
 $f=Get-ChildItem -LiteralPath $base -File -Filter ('{0:000} -*.xml' -f $id)
 if(@($f).Count -ne 1 -or $f.LastWriteTime -gt $inicio){throw "Verificar se houve edicao posterior no mapa $id"}
 if($id -eq 6 -and (Get-FileHash -LiteralPath $f.FullName).Hash -eq 'E07581F1ED5977FB2FF0E37D4FDE1BF4F82F70A55E89814112F38F559EDDEC6E'){
  [void](& "$root\Ajustes\Arena\Validar-Arena.ps1")
 }else{
 $dir=if($id -eq 6){'Arena-20261216-234236689'}else{'Mapas-20261217-095324162'}
 $old=Join-Path "$root\Backup\Hard\$dir" $f.Name
 $a=@(Ler-Identidades $old)
 $b=@(Ler-Identidades $f.FullName)
 if(($a -join '|') -cne ($b -join '|')){throw "Diferenca alem das coordenadas no mapa $id"}
 }
 $doc=[xml][IO.File]::ReadAllText($f.FullName)
 $qty=($doc.MonsterSetBase.SPOT.Config|Measure-Object Quantity -Sum).Sum
 $individual=$doc.SelectNodes('//MONSTER/Config').Count
 $falhas=@($log |Where-Object {$_ -match "Location Error .*Map:$id "}).Count
 [pscustomobject]@{mapa=$id;grupos=$doc.SelectNodes('//SPOT/Config').Count;totalConfigurado=$qty+$individual;falhas=$falhas;sha256=(Get-FileHash -LiteralPath $f.FullName).Hash}
}
$atlas=[IO.File]::ReadAllText("$root\Hard\Economia\atlas.json")|ConvertFrom-Json
$arena=$atlas.mapas |Where-Object id -eq 6
$arenaXML=@($result|Where-Object mapa -eq 6)
if($arenaXML.Count -ne 1 -or $arenaXML[0].grupos -ne 337){throw 'Verificar lotes da Arena'}
if($arena.terreno.Count -ne 187 -or $arena.spots.Count -ne 327 -or ($arena.spots|Measure-Object quantidade -Sum).Sum -ne ($arenaXML[0].totalConfigurado-10)){throw 'Atualize o atlas da Arena'}
foreach($item in $arena.spots){if($arena.terreno[$item.y][$item.x] -ne '1'){throw 'Revisar posicao no atlas'}}
$saida=[ordered]@{inicio=$inicio.ToString('s');conferencia=(Get-Date).ToString('s');mobsMundo=$mobs;capacidade=$max;livres=$max-$mobs;joinServer=$true;dataServer=$true;mapas=$result;outrosErrosDeLocalizacao=@($log|Where-Object {$_ -match 'Location Error' -and $_ -notmatch 'Map:(6|122|142) '}).Count}
$json=$saida|ConvertTo-Json -Depth 4
if($Registrar){
 $dir=Join-Path $root 'docs\evidencias'
 [void][IO.Directory]::CreateDirectory($dir)
 $file=Join-Path $dir ('mapas-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'.json')
 if(Test-Path -LiteralPath $file){throw 'Arquivo ja existe'}
 [IO.File]::WriteAllText($file,$json)
 $file
}
$json
if(@($result |Where-Object falhas -gt 0).Count){throw 'Revisar erros de localizacao'}
