#requires -Version 5.1
[CmdletBinding()]
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
$env:AWS_PAGER=''
$instance='mu-b9-windows-jogo'
$ports=44405,55901,55919
function Invoke-B9Lightsail([string[]]$Items){
    $o=& aws.exe lightsail @Items --profile mu-b9 --region us-east-2 --output json --no-cli-pager
    if($LASTEXITCODE -ne 0){throw 'Falha na API Lightsail'}
    if($o){return ($o -join [Environment]::NewLine|ConvertFrom-Json)}
}
function ConvertTo-B9Num([string]$Addr){
    $bytes=[ipaddress]::Parse($Addr).GetAddressBytes()
    if($bytes.Count -ne 4){throw 'IP invalido'}
    [Array]::Reverse($bytes)
    [BitConverter]::ToUInt32($bytes,0)
}
$vm=(Invoke-B9Lightsail @('get-instance','--instance-name',$instance)).instance
if(!$vm.isStaticIp -or $vm.publicIpAddress -ne '3.136.153.127' -or $vm.state.name -ne 'running'){throw 'Instancia divergente'}
$src=([string](Invoke-RestMethod 'https://checkip.amazonaws.com/' -TimeoutSec 12)).Trim()
if([ipaddress]::Parse($src).ToString() -ne $src){throw 'IP inesperado'}
$file=Join-Path $env:LOCALAPPDATA 'MuB9\AWS\br-teste.txt'
if((Get-FileHash -LiteralPath $file).Hash -ne '47C2D54FD1C84FE8085BF344E13530AE58E6A901B8515F281637F40899B6F764'){throw 'Lista BR divergente'}
$br=$false
$number=ConvertTo-B9Num $src
foreach($entry in [IO.File]::ReadAllLines($file)){
    $range=$entry.Split('-')
    if($number -ge (ConvertTo-B9Num $range[0]) -and $number -le (ConvertTo-B9Num $range[-1])){$br=$true;break}
}
if(!$br){throw 'Origem fora do Brasil na base DB-IP'}
function Get-B9Portas {
    $rules=@((Invoke-B9Lightsail @('get-instance-port-states','--instance-name',$instance)).portStates|Where-Object state -eq 'open')
    if(@($rules|Where-Object fromPort -eq 3389).Count -ne 1){throw 'RDP divergente'}
    foreach($r in $rules){
        if($r.fromPort -notin @(3389,44405,55901,55919) -or $r.toPort -ne $r.fromPort -or $r.protocol -ne 'tcp' -or ($r.cidrs -join ',') -ne "$src/32" -or ($r.ipv6Cidrs -join '') -or ($r.cidrListAliases -join '')){throw 'Parada. Confira enderecos e regras de entrada.'}
    }
    return $rules.fromPort
}
$now=@(Get-B9Portas)
if($Aplicar){
    foreach($port in $ports){
        if($port -in $now){continue}
        $result=Invoke-B9Lightsail @('open-instance-public-ports','--instance-name',$instance,'--port-info',"fromPort=$port,toPort=$port,protocol=tcp,cidrs=[$src/32]")
        if($result.operation.errorCode){throw 'Falha ao cadastrar o IP brasileiro'}
    }
    Start-Sleep -Seconds 3
    $now=@(Get-B9Portas)
}
"Portas TCP no Lightsail para o unico IPv4 brasileiro verificado: $($now -join ', ')"
foreach($port in $ports){
    if($port -notin $now){continue}
    $socket=[Net.Sockets.TcpClient]::new()
    try{
        $c=$socket.ConnectAsync($vm.publicIpAddress,$port)
        if(!$c.Wait(2500) -or !$socket.Connected){throw 'Sem resposta'}
        "TCP $port conectado"
    }catch{"TCP $port sem resposta"}finally{$socket.Dispose()}
}
