#requires -Version 5.1
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$data=Join-Path $root 'Server season 20.2-3\Data'
$utf=[Text.UTF8Encoding]::new($false,$true)
$sha=[Security.Cryptography.SHA256]::Create()
function Digest([string]$s){[BitConverter]::ToString($sha.ComputeHash($utf.GetBytes($s))).Replace('-','')}
function Exigir-Parados {if(Get-Process -Name GameServer,GameServerCS -ErrorAction SilentlyContinue){throw 'Mundo ativo'}}
if($Aplicar){Exigir-Parados}
$src=@{1='769D876AB1679073A4A8B2A6D9A70D0AE01ABFF7D72B1B30DC41511127F6FA39';7='CFE4DE72C2F9F60372757134CA7A40B584A823F428A81BF1E7B037860E38B385';33='4D0F5CA546543025FA4B733C3AAF3BA0273AEF48BBD9F713B6ED8F90BF1CD376';56='94B58545C76DF693EE72A22F8586A2D0B5D8AACFE9CBC43A53D2A5A9495A1E76';100='B0B141D7E005D74A2339B2DAD771845916CC5FB2E1ADB61689EBDFE1DA8465A4';132='7BAC501E46C438F9D8B04ED75A5462119C3FA19D6B8EEA835D0BB9EFC1041A7C'}
$terrain=@{1='73E665F3629D3EAFC6E9368D5B44370319936209C1BD281B6D2E31043792264F';7='451E58FC1F13B077FC28830228F2B389FEE7582C000A8F039F91517F3F6FF9D9';33='149AAC36C898BF2221896A4A015E37D7548E127D3ED8F0DB2AB23363B6FD9501';56='746A9032F5D79068009C2325F5DB9AF003A3ED1DE2E69C358D648A561ECEC715';100='EF073005253558E5478A6B553F142F2B85B260343F0C720F48DF462B12E56DF6';132='123FC2638F1E96F3307A49177A44A85E18F07CCC320BE36F62701662555EED00'}
$plan=@'
map,n,a,b,x,y
1,58,50,123,43,119
1,95,46,146,48,159
1,160,18,29,6,28
1,161,18,23,5,27
7,132,163,138,166,142
7,175,218,47,219,54
7,197,251,51,236,50
7,228,7,52,19,48
33,14,83,121,86,121
56,137,121,21,127,26
100,195,137,132,135,132
'@|ConvertFrom-Csv
$gates=([xml][IO.File]::ReadAllText("$data\Move\Gate.xml")).SelectNodes('//Gate')
$pending=@()
foreach($k in 1,7,33,56,100,132){
 $f=@(Get-ChildItem -LiteralPath "$data\Monster\MonsterSetBase" -Filter ('{0:000} -*.xml' -f $k))
 if($f.Count -ne 1){throw 'Mapa ambiguo'}
 $f=$f[0]
 $att="$data\Terrain\Terrain$($k+1).att"
 if((Get-FileHash -LiteralPath $att).Hash -ne $terrain[$k]){throw "Terreno alterado $k"}
 $cells=[IO.File]::ReadAllBytes($att)
 $walk=[bool[]]::new(65536)
 $queue=[Collections.Generic.Queue[int]]::new()
 foreach($g in $gates|Where-Object {$_.Map -eq "$k" -and $_.Flag -ne '1'}){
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
 $hash=(Get-FileHash -LiteralPath $f.FullName).Hash
 $s=[IO.File]::ReadAllText($f.FullName,$utf)
 if((Digest $s) -ne $hash){throw 'Bytes inesperados'}
 $old=$new=$s
 $ms=[regex]::Matches($s,'<Config [^>]+/>')
 $rows=@($plan|Where-Object map -eq "$k"|Sort-Object {[int]$_.n} -Descending)
 foreach($r in $rows){
  $x=[int]$r.x;$y=[int]$r.y;$m=$ms[[int]$r.n]
  $a=$x-3;$b=$y-3;$u=$x+3;$v=$y+3
  $before='PositionX="{0}" PositionY="{1}"' -f $r.a,$r.b
  $after='PositionX="{0}" PositionY="{1}"' -f $x,$y
  if($k -eq 100){
   $a=$x;$b=$y;$u=$x+1;$v=$y+1
   $before='BeginPosX="137" BeginPosY="132" EndPosX="138" EndPosY="133"'
   $after='BeginPosX="135" BeginPosY="132" EndPosX="136" EndPosY="133"'
  }
  for($j=$b;$j -le $v;$j++){for($i=$a;$i -le $u;$i++){
   $z=$i+$j*256
   if(!$walk[$z] -or $cells[$z+3] -ne 0){throw "Posicao $k $i $j"}
  }}
  $from=$m.Value.Replace($after,$before)
  $to=$m.Value.Replace($before,$after)
  if($from -ceq $to){throw 'Coordenadas divergentes'}
  $old=$old.Remove($m.Index,$m.Length).Insert($m.Index,$from)
  $new=$new.Remove($m.Index,$m.Length).Insert($m.Index,$to)
 }
 if($k -eq 132){
  $i=$ms[233].Index-1
  if($s[$i-1] -eq [char]96){$new=$s.Remove($i-1,1)}else{$old=$s.Insert($i,[string][char]96)}
 }
 if((Digest $old) -ne $src[$k] -or ($s -cne $old -and $s -cne $new)){throw "Origem divergente $k"}
 $left=([xml]$old).SelectNodes('//Config')
 $right=([xml]$new).SelectNodes('//Config')
 if($left.Count -ne $ms.Count -or $left.Count -ne $right.Count){throw 'Contagem'}
 for($idx=0;$idx -lt $left.Count;$idx++){
  if($idx -in $rows.n){
   foreach($attName in 'PositionX','PositionY','BeginPosX','BeginPosY','EndPosX','EndPosY'){
    $left[$idx].RemoveAttribute($attName);$right[$idx].RemoveAttribute($attName)
   }
  }
  if($left[$idx].OuterXml -cne $right[$idx].OuterXml){throw 'Identidade ou atributos'}
 }
 "$k $($left.Count) registros, $($rows.Count) posicoes. Original $($src[$k]) Final $(Digest $new)"
 if($s -cne $new){$pending+=@{file=$f;hash=$hash;body=$new}}
}
"$($pending.Count) arquivo(s) pendente(s)"
if(!$Aplicar -or !$pending.Count){return}
$bk=Join-Path $root ('Backup\Hard\Posicoes-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
[void][IO.Directory]::CreateDirectory($bk)
foreach($item in $pending){
 $backup=Join-Path $bk $item.file.Name
 [IO.File]::Copy($item.file.FullName,$backup,$false)
 if((Get-FileHash -LiteralPath $backup).Hash -ne $item.hash){throw 'Backup divergente'}
}
$bk
foreach($item in $pending){
 Exigir-Parados
 $path=$item.file.FullName
 if((Get-FileHash -LiteralPath $path).Hash -ne $item.hash){throw 'Arquivo mudou'}
 [IO.File]::WriteAllText($path,$item.body,$utf)
 if((Get-FileHash -LiteralPath $path).Hash -ne (Digest $item.body)){throw 'Gravacao divergente'}
}
