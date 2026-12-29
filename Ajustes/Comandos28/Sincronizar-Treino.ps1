# Atualiza somente a copia de trabalho. O gerador segue Scripts/Perfil-Vip.ps1.
param([string]$hard="$PSScriptRoot\..\Spots28\Pronto\Hard")
$ErrorActionPreference='Stop'
function ConvertTo-ChatLabel([string]$nome){
 $v=$nome.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}',''
 return ($v -replace '[^a-zA-Z0-9 ._-]','').Trim()
}
function New-ChatTrainingTable {
 $atlas=[IO.File]::ReadAllText("$hard\Economia\atlas.json")|ConvertFrom-Json
 $bichos=@{}
 foreach($mob in $atlas.monstros){$bichos[[int]$mob.id]=[int]$mob.nivel}
 $bloco=[Collections.Generic.List[string]]::new()
 $bloco.Add('local treinos = {')
 foreach($mapa in $atlas.mapas){
  if(!$mapa.spots -or !$mapa.destinos){continue}
  $destino=$mapa.destinos|Where-Object {$_.al -eq 0 -and !$_.nivelMax -and !$_.resetMin -and !$_.resetMax -and $_.nome -cmatch '^[A-Za-z0-9 ._-]{1,36}$'}|Sort-Object nivel,zen,id|Select-Object -First 1
  if(!$destino -or [int]$destino.zen -lt 0 -or [int]$destino.nivel -lt 0){continue}
  $grupos=[Collections.Generic.List[string]]::new()
  foreach($spot in $mapa.spots){
   $x=[int]$spot.x;$y=[int]$spot.y;$mobId=[int]$spot.id
   if(!$bichos.ContainsKey($mobId) -or $x -lt 0 -or $x -gt 255 -or $y -lt 0 -or $y -gt 255){continue}
   $nome=ConvertTo-ChatLabel ([string]$spot.nome)
   if(!$nome){continue}
   $nome=$nome.Substring(0,[math]::Min(32,$nome.Length))
   $grupos.Add(('        {{"{0}",{1},{2},{3}}},' -f $nome,$bichos[$mobId],$x,$y))
  }
  if(!$grupos.Count){continue}
  $bloco.Add(('    {{"{0}",{1},{2},{{' -f $destino.nome,[int]$destino.nivel,[int]$destino.zen))
  $bloco.AddRange($grupos)
  $bloco.Add('    }},')
 }
 $bloco.Add('}')
 if($bloco.Count -le 2){throw 'Atlas sem destinos publicos de treino'}
 return ($bloco -join [Environment]::NewLine)
}
$alvo=Join-Path $PSScriptRoot 'B9Consultas.lua'
$lua=[IO.File]::ReadAllText($alvo)
$re=[regex]'(?ms)^local treinos = \{\r?\n.*?^\}(?=\r?$)'
if($re.Matches($lua).Count -ne 1){throw 'Treinos ausentes ou duplicados'}
$dados=New-ChatTrainingTable
$nova=$re.Replace($lua,$dados)
[IO.File]::WriteAllText($alvo,($nova -replace "\r?\n",[Environment]::NewLine),[Text.UTF8Encoding]::new($false))
"Grupos de treino publicados " + ([regex]::Matches($dados,'(?m)^        \{"').Count)