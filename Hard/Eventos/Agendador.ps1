#requires -Version 5.1
[CmdletBinding()]
param([switch]$Continuo)
$ErrorActionPreference='Stop'
if(!('MuB9.Eventos.Agendador' -as [type])){
 Add-Type -Path "$PSScriptRoot\AgendaNativa.cs","$PSScriptRoot\Agendador.cs" -ReferencedAssemblies System.Core,System.Xml,System.Xml.Linq,System.Web.Extensions
}
$dest=Join-Path $PSScriptRoot 'Privado'
do{
 $agora=[MuB9.Eventos.Arquivo]::Local()
 $state=[MuB9.Eventos.Agendador]::Tick($PSScriptRoot,$dest,$agora)
 [pscustomobject]@{Ambiente=$state.ambiente;Horario=$state.atualizadoEm;Ativos=(($state.ativos|ForEach-Object nome) -join ', ');XP=$state.efeitos['xp'];ChaosPP=$state.efeitos['chaosPP'];Registros=$state.historico.Count}
 if($Continuo){
    $agora=[MuB9.Eventos.Arquivo]::Local()
    Start-Sleep -Seconds ([Math]::Max(1,60-$agora.Second))
 }
}while($Continuo)
