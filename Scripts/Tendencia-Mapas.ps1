#requires -Version 5.1
# Usa somente contagens e chaves numéricas do relatório da partida.
[CmdletBinding()]
param([ValidateRange(1,100)][int]$Partidas=10,[switch]$Json)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$dir=Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\evidencias'
$unicas=@{}
foreach($f in (Get-ChildItem -LiteralPath $dir -File -Filter 'partida-*.json'|Sort-Object LastWriteTimeUtc -Descending)){
 if($f.Length -gt 2MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
 $doc=[IO.File]::ReadAllText($f.FullName)|ConvertFrom-Json
 foreach($w in $doc.mundos){
  if($w.mundo -cne 'GameServer' -or !$w.pronto -or $w.inicio -notmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d$'){continue}
  if(!$unicas.ContainsKey($w.inicio)){$unicas[$w.inicio]=$w}
 }
}
$datas=@($unicas.Keys|Sort-Object -Descending|Select-Object -First $Partidas)
if(!$datas.Count){throw 'Registre uma partida com Scripts\Conferir-Partida.ps1 -Registrar.'}
$pontos=@{}
$evolucao=@(foreach($hora in $datas){
  $w=$unicas[$hora];$vistos=@{};$arena=0
  foreach($e in $w.falhasDePosicao){
    if([int]$e.mapa -eq 6){$arena++}
    $chave='{0}/{1}/{2}' -f [int]$e.mapa,[int]$e.ordem,[int]$e.classe
    if($vistos.ContainsKey($chave)){continue}
    $vistos[$chave]=$true
    if(!$pontos.ContainsKey($chave)){
      $pontos[$chave]=[pscustomobject]@{Mapa=[int]$e.mapa;Ordem=[int]$e.ordem;Classe=[int]$e.classe;Partidas=0;Ultima=$hora;Atual=($hora -eq $datas[0])}
    }
    $pontos[$chave].Partidas++
  }
  [pscustomobject]@{Inicio=$hora;Pontos=$vistos.Count;FalhasArena=$arena}
})
$recorrentes=@($pontos.Values|Where-Object {$_.Partidas -ge 2}|Sort-Object @{Expression='Partidas';Descending=$true},Mapa,Ordem)
$atuais=@($pontos.Values|Where-Object {$_.Atual}|Sort-Object Mapa,Ordem)
if($Json){
 [pscustomobject]@{partidas=$evolucao;recorrentes=$recorrentes;atuais=$atuais}|ConvertTo-Json -Depth 5
 return
}
'Partidas distintas do mundo normal'
$evolucao|Format-Table -AutoSize
'Pontos da partida mais recente e ocorrências no período'
if($atuais.Count){$atuais|Format-Table Mapa,Ordem,Classe,Partidas -AutoSize}else{'Nenhum ponto com falha.'}
'Pontos em mais de uma partida. Confira a data antes de atribuir a falha ao perfil atual.'
if($recorrentes.Count){$recorrentes|Format-Table -AutoSize}else{'Nenhuma repetição no período.'}
