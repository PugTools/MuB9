#requires -Version 5.1
# Cria exclusivamente sete regras de bloqueio. Nao edita regras existentes.
[CmdletBinding()]
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Join-Path (Split-Path -Parent $PSScriptRoot) 'Server season 20.2-3'
$ranges=@('0.0.0.0-126.255.255.255','128.0.0.0-255.255.255.255','::2-ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff')
$list=foreach($name in 'DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS'){
    $exe=if($name -eq 'GameServerCS'){'GameServer.exe'}else{"$name.exe"}
    $file=Get-Item -LiteralPath (Join-Path $root "$name\$exe")
    [pscustomobject]@{Id="MUDevs-Local-20-2-3-$name";Label="MUDevs local 20.2-3 - Bloquear entrada externa - $name";Program=$file.FullName}
}
if(-not $Aplicar){$list;return}
if(-not [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)){
    throw 'Este comando administrativo precisa do UAC.'
}
foreach($item in $list){
    $prior=Get-NetFirewallRule -PolicyStore PersistentStore -Name $item.Id -ErrorAction SilentlyContinue
    if($prior){continue}
    New-NetFirewallRule -PolicyStore PersistentStore -Name $item.Id -DisplayName $item.Label -Group 'MUDevs local 20.2-3' -Enabled True -Profile Any -Direction Inbound -Action Block -Protocol Any -RemoteAddress $ranges -Program $item.Program | Out-Null
}
