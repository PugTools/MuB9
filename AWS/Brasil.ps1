#requires -Version 5.1
[CmdletBinding()]
param([switch]$Conferir)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$lista=Join-Path $PSScriptRoot 'Brasil.txt'
if((Get-FileHash -LiteralPath $lista).Hash -cne '47C2D54FD1C84FE8085BF344E13530AE58E6A901B8515F281637F40899B6F764'){throw 'Lista IPv4 diferente da revisada'}
$br=[IO.File]::ReadAllLines($lista)
if($br.Count -ne 6625){throw 'Lista de enderecos incompleta'}
# Complemento de BR. O loopback e reservado aos processos internos.
function ConvertTo-B9Numero([string]$ip){
    $octets=[ipaddress]::Parse($ip).GetAddressBytes()
    if($octets.Length -ne 4){throw 'Somente IPv4'}
    return ([long]$octets[0]*16777216+[long]$octets[1]*65536+[long]$octets[2]*256+$octets[3])
}
function ConvertTo-B9Ipv4([long]$n){return ('{0}.{1}.{2}.{3}' -f ($n -shr 24),(($n -shr 16) -band 255),(($n -shr 8) -band 255),($n -band 255))}
function New-B9Intervalo([long]$a,[long]$b){
    if($b -lt $a){return}
    if($a -eq $b){return ConvertTo-B9Ipv4 $a}
    (ConvertTo-B9Ipv4 $a)+'-'+(ConvertTo-B9Ipv4 $b)
}
$next=1L
$bloqueios=@(foreach($row in $br){
    $split=$row.Split('-')
    $lo=ConvertTo-B9Numero $split[0]
    $hi=ConvertTo-B9Numero $split[-1]
    if($lo -lt $next -or $hi -lt $lo){throw 'Sobreposicao de intervalos'}
    if($next -lt 2130706432L -and $lo -ge 2147483648L){
        New-B9Intervalo $next 2130706431L
        $next=2147483648L
    }
    New-B9Intervalo $next ($lo-1)
    $next=$hi+1
})
$bloqueios+=New-B9Intervalo $next 4294967294L
$ports=@(44405,55901,55919)
$paths=@('ConnectServer\ConnectServer.exe','GameServer\GameServer.exe','GameServerCS\GameServer.exe')
$server=Join-Path $PSScriptRoot 'Server season 20.2-3'
foreach($file in $paths){if(!(Test-Path -LiteralPath (Join-Path $server $file))){throw "Ausente $file"}}
"BR $($br.Count), complemento IPv4 $($bloqueios.Count), portas TCP $ports"
if($Conferir){return}
if($PSScriptRoot -ine 'C:\MuB9' -or (Get-CimInstance Win32_OperatingSystem).ProductType -ne 3 -or (Get-Content 'C:\ProgramData\MuB9-Deploy\origem.txt' -Raw).Trim() -ne 'MU-B9-WIN2022-OHIO'){throw 'Somente no Lightsail'}
if((Get-Service MpsSvc).Status -ne 'Running' -or @(Get-NetFirewallProfile -PolicyStore ActiveStore | Where-Object {$_.Enabled -ne 'True' -or $_.DefaultInboundAction -eq 'Allow'}).Count){throw 'Revise a protecao de entrada do Windows'}
function Add-B9Faixas([string]$Name,$Ranges,$Action,$LocalPort,$Program){
    for($i=0;$i -lt $Ranges.Count;$i+=150){
        $id="MuB9-BR-202612-$Name-$i"
        $slice=$Ranges[$i..([Math]::Min($i+149,$Ranges.Count-1))]
        $opt=@{Name=$id;DisplayName=$id;Group='MuB9 Brasil';Direction='Inbound';Profile='Any';Enabled='True';Action=$Action;Protocol='TCP';LocalPort=$LocalPort;RemoteAddress=$slice}
        if($Program){$opt.Program=$Program}
        if(!(Get-NetFirewallRule -Name $id -ErrorAction SilentlyContinue)){
            New-NetFirewallRule @opt -ErrorAction Stop | Out-Null
        }
        $r=Get-NetFirewallRule -Name $id -PolicyStore ActiveStore -ErrorAction Stop
        $actual=@(($r|Get-NetFirewallAddressFilter).RemoteAddress)
        if($r.Enabled -ne 'True' -or $r.Direction -ne 'Inbound' -or $r.Action -ne $Action -or $actual -contains 'Any' -or $actual.Count -eq 0){throw "Regra nao confirmada em $id"}
    }
}
Add-B9Faixas 'v6' @('::/0') 'Block' $ports $null
Add-B9Faixas 'excetoBR' $bloqueios 'Block' $ports $null
for($j=0;$j -lt $ports.Count;$j++){Add-B9Faixas $ports[$j] $br 'Allow' $ports[$j] (Join-Path $server $paths[$j])}
Write-Host 'Regras BR ativas para os tres executaveis. Banco e painel sem regra publica.'
