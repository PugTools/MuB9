#requires -Version 5.1
[CmdletBinding()]
param([switch]$Modelo,[switch]$SeNecessario)
$ErrorActionPreference='Stop'
$base=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$native=Join-Path $base 'Server season 20.2-3'
$dst=Join-Path $PSScriptRoot 'agenda.json'
$candidate=''
if($Modelo){
  $candidate=Join-Path $PSScriptRoot 'Modelo'
  if(!(Test-Path -LiteralPath "$candidate\Data\Event\BloodCastle.dat")){throw 'Gere o perfil candidato antes de simular.'}
  $dst=Join-Path $candidate 'agenda.json'
}
if($SeNecessario -and (Test-Path -LiteralPath $dst -PathType Leaf)){
  $sp=[TimeZoneInfo]::FindSystemTimeZoneById('E. South America Standard Time')
  $dia=[TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow,$sp).ToString('yyyy-MM-dd',[cultureinfo]::InvariantCulture)
  $f=[IO.File]::OpenText($dst)
  try{
    $trecho=New-Object char[] 480
    $total=$f.Read($trecho,0,$trecho.Length)
    $inicio=[string]::new($trecho,0,$total)
    if($inicio -match '^\{"fuso":"America/Sao_Paulo","atualizadoEm":"(\d{4}-\d{2}-\d{2})T[^"]+","de":"([^"]+)","ate":"([^"]+)"' -and
       $Matches[1] -eq $dia -and $Matches[2] -le $dia -and $Matches[3] -ge $dia){return}
  }finally{$f.Dispose()}
}
if(!('MuB9.Eventos.AgendaNativa' -as [type])){
 Add-Type -Path "$PSScriptRoot\AgendaNativa.cs" -ReferencedAssemblies System.Core,System.Xml,System.Xml.Linq,System.Web.Extensions
}
$today=[MuB9.Eventos.Arquivo]::Local().Date
$first=$today.AddDays(1-$today.Day)
$start=if($today.Day -eq 1){$first.AddDays(-1)}else{$first}
$end=$first.AddMonths(2).AddDays(-1)
$agenda=[MuB9.Eventos.AgendaNativa]::new($native,$candidate,$start,$end)
$count=$agenda.Exportar($dst)
"$count horários programados em $dst"
