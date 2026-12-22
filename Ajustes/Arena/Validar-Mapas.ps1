#requires -Version 5.1
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$data=Join-Path $root 'Server season 20.2-3\Data'
$old=@{122='DDDE0730267B8AACA25379FDB20B12C27231799BE67CDBFF78781BBFDCAB5582';142='E47ED87475C811A264C3FA1874613908CA7F1821DA31C8E35B551DD17F918D03'}
$terrain=@{122='113BD6CDD498A0BB29B2A0F76C6A7ECF325740A8AE6A647BDF0C2B1A4ADA9398';142='AAC3B6252BA10EF30C2CB033227EEDEE657B42578CF06F2A5918B7E53609E965'}
$plan=Import-Csv -LiteralPath "$PSScriptRoot\outros-spots.csv"
$gates=([xml][IO.File]::ReadAllText("$data\Move\Gate.xml")).SelectNodes('//Gate')
$backup=Join-Path $root ('Backup\Hard\Mapas-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
$files=@()
foreach($k in 122,142){
 $f=(Get-ChildItem -LiteralPath "$data\Monster\MonsterSetBase" -Filter "$k -*.xml").FullName
 $att="$data\Terrain\Terrain$($k+1).att"
 if((Get-FileHash -LiteralPath $att).Hash -ne $terrain[$k]){throw 'Terreno mudou'}
 $cells=[IO.File]::ReadAllBytes($att)
 $walk=[bool[]]::new(65536)
 $queue=[Collections.Generic.Queue[int]]::new()
 foreach($g in $gates|Where-Object {$_.Map -eq "$k" -and $_.Flag -ne '1' -and $_.Index -ne '590'}){
  for($y=[int]$g.Y;$y -le [int]$g.TY;$y++){for($x=[int]$g.X;$x -le [int]$g.TX;$x++){
   $n=$x+$y*256
   if($cells[$n+3] -lt 2){$walk[$n]=$true;$queue.Enqueue($n)}
  }}
 }
 while($queue.Count){
  $n=$queue.Dequeue()
  foreach($v in ($n-1),($n+1),($n-256),($n+256)){
   if($v -ge 0 -and $v -lt 65536 -and !$walk[$v] -and $cells[$v+3] -lt 2 -and [Math]::Abs($v%256-$n%256) -le 1){$walk[$v]=$true;$queue.Enqueue($v)}
  }
 }
 $before=[IO.File]::ReadAllText($f,[Text.UTF8Encoding]::new($false,$true))
 $after=$before
 $all=[regex]::Matches($before,'<Config [^>]*?/>')
 $changes=@($plan|Where-Object mapa -eq "$k"|Sort-Object {[int]$_.ordem} -Descending)
 if(($k -eq 122 -and $changes.Count -ne 197) -or ($k -eq 142 -and $changes.Count -ne 15)){throw 'Plano incompleto'}
 $pattern='BeginPosX="\d+" BeginPosY="\d+" EndPosX="\d+" EndPosY="\d+"'
 foreach($r in $changes){
  $m=$all[[int]$r.ordem]
  if($m.Value -notmatch ('Class="'+$r.classe+'"') -or $r.classe -eq '925'){throw 'Ordem mudou'}
  $spot=[int]$r.tx -gt 0
  $endX=if($spot){[int]$r.tx}else{[int]$r.x}
  $endY=if($spot){[int]$r.ty}else{[int]$r.y}
  for($j=[int]$r.y;$j -le $endY;$j++){
   for($i=[int]$r.x;$i -le $endX;$i++){
    $n=$i+$j*256
    if(!$walk[$n] -or $cells[3+$n] -ne 0){throw "Obstaculo $k $i $j"}
   }
  }
  if($spot){$line=$m.Value -replace $pattern,('BeginPosX="{0}" BeginPosY="{1}" EndPosX="{2}" EndPosY="{3}"' -f $r.x,$r.y,$r.tx,$r.ty)}
  else{$line=$m.Value -replace 'PositionX="\d+" PositionY="\d+"',('PositionX="{0}" PositionY="{1}"' -f $r.x,$r.y)}
  $after=$after.Remove($m.Index,$m.Length).Insert($m.Index,$line)
 }
 $nodes=([xml]$after).SelectNodes('//Config')
 foreach($r in $changes){
  $nd=$nodes[[int]$r.ordem]
  if($nd.ParentNode.Name -eq 'SPOT'){
   if($nd.BeginPosX -ne $r.x -or $nd.BeginPosY -ne $r.y -or $nd.EndPosX -ne $r.tx -or $nd.EndPosY -ne $r.ty){throw 'Grupo divergente'}
  }elseif($nd.ParentNode.Name -ne 'MONSTER' -or $nd.PositionX -ne $r.x -or $nd.PositionY -ne $r.y){throw 'Ponto divergente'}
 }
 "Mapa $k validado. $($changes.Count) linhas em terreno acessivel"
 if($after -ceq $before){'Ja aplicado';continue}
 if($k -eq 122 -and (Get-FileHash -LiteralPath $f).Hash -eq 'E1066682452399478923C3BBB6B13851C57EAFD22A5482ECA487F4140E8E6820'){$old[$k]='E1066682452399478923C3BBB6B13851C57EAFD22A5482ECA487F4140E8E6820'}
 if((Get-FileHash -LiteralPath $f).Hash -ne $old[$k]){throw 'Origem alterada. Preservando.'}
 if($Aplicar){
  [void][IO.Directory]::CreateDirectory($backup)
  $bak=Join-Path $backup (Split-Path -Leaf $f)
  [IO.File]::Copy($f,$bak,$false)
  if((Get-FileHash -LiteralPath $bak).Hash -ne $old[$k]){throw 'Backup divergente.'}
  $new="$backup\candidato-$k.xml"
  [IO.File]::WriteAllText($new,$after,[Text.UTF8Encoding]::new(([IO.File]::ReadAllBytes($f)[0] -eq 239)))
  $files+=@{origem=$new;destino=$f;hash=$old[$k]}
 }
}
if($files.Count){
 foreach($item in $files){
  if((Get-FileHash -LiteralPath $item.destino).Hash -ne $item.hash){throw 'Alteracao concorrente'}
  [IO.File]::Copy($item.origem,$item.destino,$true)
  if((Get-FileHash -LiteralPath $item.destino).Hash -ne (Get-FileHash -LiteralPath $item.origem).Hash){throw 'Verificar copia'}
 }
 $backup
}