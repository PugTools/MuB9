#requires -Version 5.1
# Verificacao manual. Nao abrir sockets descartaveis em todos os mundos.
$ErrorActionPreference='Stop'
$ip='3.136.153.127'
$clients=@(Get-Process -Name main -ErrorAction SilentlyContinue)
if($clients.Count){
    $active=@(Get-NetTCPConnection -State Established -RemoteAddress $ip -RemotePort 44405,55901,55919 -ErrorAction SilentlyContinue |
        Where-Object OwningProcess -in $clients.Id)
    if(!$active.Count){throw 'Cliente aberto sem conexao confirmada ao MU B9 no momento. Nao foi feito outro acesso.'}
    $active | Select-Object RemoteAddress,RemotePort,State,OwningProcess
}else{
    & "$PSScriptRoot\Testar-Mundo.ps1"
}
$status=Invoke-RestMethod -Uri "https://$ip/api/status" -TimeoutSec 12
if(!$status.sql -or !$status.jogo -or !$status.mundoCS -or $status.teste){throw 'Confira o status do portal, SQL e dos mundos.'}
'Portal confirma os dois mundos e o SQL. A troca para o mundo CS requer teste dentro do jogo.'
