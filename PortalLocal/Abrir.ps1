#requires -Version 5.1
$ErrorActionPreference='Stop'
$exe=Join-Path $PSScriptRoot 'PortalMU.exe'
$file=Join-Path $PSScriptRoot 'instancia.txt'
function Get-PortalLocal {
    if (-not (Test-Path -LiteralPath $file)) {return}
    $text=([IO.File]::ReadAllText($file)).Trim()
    if ($text -notmatch '^(\d+) (\d+)$') {return}
    $number=[int]$Matches[1]
    $port=[int]$Matches[2]
    $p=Get-Process -Id $number -ErrorAction SilentlyContinue
    if (-not $p -or $p.Path -ne $exe) {return}
    $sockets=@(Get-NetTCPConnection -State Listen -OwningProcess $number -ErrorAction SilentlyContinue)
    if($sockets.Count -ne 1 -or $sockets[0].LocalAddress -ne '127.0.0.1' -or $sockets[0].LocalPort -ne $port){return}
    return "http://127.0.0.1:$port/"
}
$url=Get-PortalLocal
if(-not $url){
    $p=Start-Process -FilePath $exe -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru
    $limit=[DateTime]::UtcNow.AddSeconds(12)
    do{
        Start-Sleep -Milliseconds 350
        if($p.HasExited){throw 'Falha ao abrir o portal. Confira os caminhos do pacote.'}
        $url=Get-PortalLocal
    }until($url -or [DateTime]::UtcNow -gt $limit)
}
if(-not $url){throw 'Nao foi possivel verificar o endereco local do portal.'}
Write-Host "Portal local em $url"
Start-Process -FilePath $url
