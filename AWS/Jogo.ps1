#requires -Version 5.1
[CmdletBinding()]
param([switch]$Aplicar,[switch]$ConferirPacote)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$map=@{
    44405='ConnectServer\ConnectServer.exe'
    55901='GameServer\GameServer.exe'
    55919='GameServerCS\GameServer.exe'
}
$root=Join-Path $PSScriptRoot 'Server season 20.2-3'
foreach($p in $map.Keys){
    if(!(Test-Path -LiteralPath (Join-Path $root $map[$p]) -PathType Leaf)){throw "Executavel ausente em TCP $p"}
}
if($ConferirPacote){return}
if($PSScriptRoot -ine 'C:\MuB9' -or (Get-CimInstance Win32_OperatingSystem).ProductType -ne 3 -or (Get-Content 'C:\ProgramData\MuB9-Deploy\origem.txt' -Raw).Trim() -ne 'MU-B9-WIN2022-OHIO'){throw 'Somente na nova maquina Lightsail'}
$profiles=@(Get-NetFirewallProfile -PolicyStore ActiveStore)
if((Get-Service MpsSvc).Status -ne 'Running' -or $profiles.Count -ne 3 -or @($profiles|Where-Object {$_.Enabled -ne 'True' -or $_.DefaultInboundAction -eq 'Allow'}).Count){throw 'Revise a protecao de entrada do Windows'}
if(Get-NetFirewallRule -Group 'MuB9 Brasil' -Enabled True -ErrorAction SilentlyContinue){throw 'O filtro anterior esta instalado. Revise antes de publicar.'}
foreach($p in ($map.Keys|Sort-Object)){
    $exe=Join-Path $root $map[$p]
    $id="MuB9-Jogo-IPv4-$p"
    if($Aplicar -and !(Get-NetFirewallRule -Name $id -ErrorAction SilentlyContinue)){
        New-NetFirewallRule -Name $id -DisplayName $id -Group 'MuB9 Jogo' -Direction Inbound -Profile Any -Enabled True -Action Allow -Protocol TCP -LocalPort $p -RemoteAddress '1.0.0.0-223.255.255.255' -Program $exe | Out-Null
    }
    $rule=Get-NetFirewallRule -Name $id -PolicyStore ActiveStore
    $f=$rule|Get-NetFirewallPortFilter
    $a=$rule|Get-NetFirewallApplicationFilter
    $ip=@(($rule|Get-NetFirewallAddressFilter).RemoteAddress|Sort-Object)
    if($rule.Enabled -ne 'True' -or $rule.Action -ne 'Allow' -or $rule.Direction -ne 'Inbound' -or $rule.Profile -ne 'Any' -or $a.Program -ine $exe -or $f.Protocol -ne 'TCP' -or ($f.LocalPort -join ',') -ne "$p"){throw "Revise a regra $id"}
    if(($ip -join ',') -ne '1.0.0.0-223.255.255.255'){throw "Revise os IPv4 em $id $ip"}
    Write-Host "Windows IPv4 TCP $p $($map[$p]) OK"
}
