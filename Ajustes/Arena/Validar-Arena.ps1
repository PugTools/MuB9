#requires -Version 5.1
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$data=Join-Path $root 'Server season 20.2-3\Data'
$file=Join-Path $data 'Monster\MonsterSetBase\006 - Arena.xml'
$att=Join-Path $data 'Terrain\Terrain7.att'
$original='8F5E4F3E46D4C628FC99D0242F56F1E2D9F9B0883FD5A5F7FE14F6BA6A75E90B'
$hash=(Get-FileHash -LiteralPath $file).Hash
# O perfil ajustado mantém os 337 retângulos e altera a população e os reforços.
# Nunca voltar ao perfil antigo com -Aplicar quando o mapa novo já está em uso.
if($hash -eq 'E07581F1ED5977FB2FF0E37D4FDE1BF4F82F70A55E89814112F38F559EDDEC6E'){
    $relatorio=& "$root\Scripts\Ajustar-Arena.ps1" -ConferirAtual
    "Arena verificada. Grupos $($relatorio.Grupos), monstros $($relatorio.Total), classes de treino $($relatorio.ClassesTreino), casas acessiveis cobertas $($relatorio.CasasLivresCobertas)"
    return
}
if((Get-FileHash -LiteralPath $att).Hash -ne '556820D17B6BF377B44BA0C47CB3260872CC7DA47AB3763CE85C3EBB3F02B7E0'){throw 'Terreno diferente da base analisada.'}
$raw=[IO.File]::ReadAllBytes($file)
$enc=[Text.UTF8Encoding]::new(($raw[0] -eq 239),$true)
$before=[IO.File]::ReadAllText($file,$enc)
$positions=Get-Content -LiteralPath "$PSScriptRoot\posicoes.csv" | Select-Object -Skip 1
if($positions.Count -ne 337){throw 'Plano incompleto'}
$xml=[xml]$before
$groups=@($xml.MonsterSetBase.SPOT.Config)
if($groups.Count -ne $positions.Count){throw 'Conjunto alterado'}
$bytes=[IO.File]::ReadAllBytes($att)
$walk=[bool[]]::new(65536)
$queue=[Collections.Generic.Queue[int]]::new()
$gate=62+117*256
$walk[$gate]=$true
$queue.Enqueue($gate)
while($queue.Count){
 $n=$queue.Dequeue()
 foreach($d in @(-256,-1,1,256)){
  $v=$n+$d
  if($v -ge 0 -and $v -lt 65536 -and !$walk[$v] -and $bytes[$v+3] -lt 2 -and [Math]::Abs($n%256-$v%256) -le 1){$walk[$v]=$true;$queue.Enqueue($v)}
 }
}
$coverage=[Collections.Generic.HashSet[int]]::new()
$starts=[Collections.Generic.HashSet[int]]::new()
$index=[int[]]@(0)
$qty=0
$re='BeginPosX="\d+" BeginPosY="\d+" EndPosX="\d+" EndPosY="\d+"'
for($i=0;$i -lt $positions.Count;$i++){
 $cl,$q,$x,$y,$tx,$ty=[int[]]$positions[$i].Split(',')
 if($cl -ne [int]$groups[$i].Class -or $q -ne [int]$groups[$i].Quantity){throw "Classe ou quantidade diferente no grupo $i"}
 $qty+=$q
 if($x -lt 1 -or $y -lt 1 -or $tx -gt 100 -or $ty -ge 117 -or $x -ge $tx -or $y -ge $ty -or (($tx-$x)*($ty-$y)) -lt $q -or !$starts.Add($x+$y*256)){throw "Retangulo invalido $i"}
 for($j=$y;$j -le $ty;$j++){
  for($k=$x;$k -le $tx;$k++){
   $v=$k+$j*256
   if(!$walk[$v] -or $bytes[$v+3] -ne 0 -or ($j -gt 96 -and $k -ge 54 -and $k -le 70)){throw "Casa proibida $k,$j"}
   [void]$coverage.Add($v)
  }
 }
}
$after=[regex]::Replace($before,$re,[Text.RegularExpressions.MatchEvaluator]{
 param($match)
 $a=$positions[$index[0]].Split(',')
 $index[0]++
 'BeginPosX="{0}" BeginPosY="{1}" EndPosX="{2}" EndPosY="{3}"' -f $a[2],$a[3],$a[4],$a[5]
})
if($index[0] -ne 337 -or $qty -ne 3754){throw 'Contagem divergente.'}
$after=$after.Replace('Todos os 111 spots Hardcore preservados. Cada spot de farm recebeu dois reforcos SOBREPOSTOS; Blood Castle adicional nas jaulas.', 'Grupos originais redistribuidos no terreno acessivel pelo portao 50. Jaulas indicam origem dos grupos.').Replace('Reforco 1 sobreposto','Reforco 1').Replace('Reforco 2 sobreposto','Reforco 2').Replace('Posicao anterior confirmada','Grupo original')
[void]([xml]$after)
"Validacao concluida. Grupos $($starts.Count), monstros $qty, casas acessiveis cobertas $($coverage.Count)"
if($before -ceq $after){'Plano ja aplicado';return}
if($hash -ne $original){throw 'Arquivo atualizado por outra pessoa. Preservando.'}
if(!$Aplicar){'Somente simulacao';return}
$bac=Join-Path $root ('Backup\Hard\Arena-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
[void][IO.Directory]::CreateDirectory($bac)
$bak=Join-Path $bac '006 - Arena.xml'
[IO.File]::Copy($file,$bak,$false)
if((Get-FileHash -LiteralPath $bak).Hash -ne $hash){throw 'Copia divergente'}
$test=Join-Path $bac 'redistribuicao.xml'
[IO.File]::WriteAllText($test,$after,$enc)
if([IO.File]::ReadAllText($test,$enc) -cne $after -or (Get-FileHash -LiteralPath $file).Hash -ne $hash){throw 'Alteracao concorrente.'}
[IO.File]::Copy($test,$file,$true)
if((Get-FileHash -LiteralPath $file).Hash -ne (Get-FileHash -LiteralPath $test).Hash){throw 'Confirmar copia do destino'}
"Backup $bak"
(Get-FileHash -LiteralPath $file).Hash
