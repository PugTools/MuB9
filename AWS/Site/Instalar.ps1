#requires -RunAsAdministrator
#requires -Version 5.1
$ErrorActionPreference='Stop'
if($env:COMPUTERNAME -ne 'EC2AMAZ-AVPAHL3'){throw 'Servidor incorreto'}
$root='C:\B9Web'
if((Get-FileHash "$root\caddy.exe").Hash -ne '2622E239C79DF700B0EB92CBD950D1EDEE365E155A7859F358F0E55F002DF591'){throw 'Verifique Caddy'}
if((Get-Item "$root\dist\MU-B9-S20.2-3-PTBR-Brasil.zip").Length -ne 2113721876){throw 'Falta cliente'}
$front='B9Https'
$back='B9Jogadores'
function Install-WebB9([string]$name,[string]$command){
    $existing=Get-CimInstance Win32_Service -Filter "Name='$name'"
    if($existing){
        if($existing.PathName -ne $command -or $existing.StartName -ne 'NT AUTHORITY\LocalService'){throw "Servico desconhecido $name"}
    }else{
        & sc.exe create $name binPath= $command start= auto obj= 'NT AUTHORITY\LocalService' DisplayName= "MU B9 - $name"
        if($LASTEXITCODE){throw 'Falha na identidade do servico'}
        & sc.exe failure $name reset= 86400 actions= restart/10000/restart/30000/restart/60000
        if($LASTEXITCODE){throw 'Falha na recuperacao'}
    }
}
$settings="$root\gateway.txt"
if(!(Test-Path $settings)){
    $probe=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0)
    $probe.Start()
    $port=$probe.LocalEndpoint.Port
    $probe.Stop()
    $buf=[byte[]]::new(32)
    $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
    try{$rng.GetBytes($buf)}finally{$rng.Dispose()}
    $token=[BitConverter]::ToString($buf).Replace('-','').ToLowerInvariant()
    & netsh.exe http add urlacl "url=http://127.0.0.1:$port/" 'sddl=D:(A;;GX;;;LS)'
    if($LASTEXITCODE){throw 'URL local indisponivel'}
    [IO.File]::WriteAllLines($settings,[string[]]@($port,$token),[Text.Encoding]::ASCII)
}
$lines=[IO.File]::ReadAllLines($settings)
$port=[int]$lines[0]
$token=$lines[1]
if($token -cnotmatch '^[a-f0-9]{64}$'){throw 'Configuracao invalida'}
$cfg=[IO.File]::ReadAllText("$PSScriptRoot\Caddyfile").Replace('B9PORT',"$port").Replace('B9TOKEN',$token)
[IO.File]::WriteAllText("$root\Caddyfile.new",$cfg,[Text.UTF8Encoding]::new($false))
$validation=Start-Process -FilePath "$root\caddy.exe" -ArgumentList "validate --config $root\Caddyfile.new --adapter caddyfile" -WindowStyle Hidden -Wait -PassThru -RedirectStandardError "$root\var\validar.txt"
if($validation.ExitCode){throw 'Verifique o Caddyfile'}
Install-WebB9 $back "$root\Jogadores.exe"
Install-WebB9 $front "$root\caddy.exe run --config $root\Caddyfile --adapter caddyfile"
$binChanged=!(Test-Path "$root\Jogadores.exe") -or (Get-FileHash "$root\Jogadores.exe").Hash -ne (Get-FileHash "$PSScriptRoot\Jogadores.exe").Hash
if($binChanged){
    if((Get-Service $back).Status -eq 'Running'){Stop-Service $back}
    Copy-Item -LiteralPath "$PSScriptRoot\Jogadores.exe" -Destination "$root\Jogadores.exe"
}
Start-Service $back
$webHeaders=@{'X-B9-Proxy'=$token;'X-B9-IP'='127.0.0.1'}
$state=Invoke-RestMethod "http://127.0.0.1:$port/api/status" -Headers $webHeaders -TimeoutSec 25
if(!$state.sql -or $state.teste){throw 'Portal sem banco ou em teste'}
Write-Host "Portal OK. SQL $($state.sql), jogo $($state.jogo), CS $($state.mundoCS)"
[void][IO.Directory]::CreateDirectory("$root\www")
foreach($file in 'index.html','cadastro.html','hard.js','hard.css','portal.js','portal.css','arte2.jpg','arte3.jpg','favicon.ico'){
    Copy-Item -LiteralPath "$PSScriptRoot\www\$file" -Destination "$root\www\$file"
}
$change=!(Test-Path "$root\Caddyfile") -or [IO.File]::ReadAllText("$root\Caddyfile") -cne $cfg
if($change){
    if((Get-Service $front).Status -eq 'Running'){Stop-Service $front}
    Copy-Item -LiteralPath "$root\Caddyfile.new" -Destination "$root\Caddyfile"
}
if(!(Get-NetFirewallRule -Name B9WebPublico -ErrorAction SilentlyContinue)){
    New-NetFirewallRule -Name B9WebPublico -DisplayName 'MU B9 - HTTP e HTTPS' -Enabled True -Profile Any -Direction Inbound -Action Allow -Program "$root\caddy.exe" -Protocol TCP -LocalPort 80,443 -RemoteAddress '1.0.0.0-223.255.255.255' | Out-Null
}
Start-Service $front
Get-Service $back,$front | Format-Table Status,Name

