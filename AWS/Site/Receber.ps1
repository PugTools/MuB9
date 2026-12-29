$ErrorActionPreference='Stop'
$root='C:\B9Web'
if($env:COMPUTERNAME -ne 'EC2AMAZ-AVPAHL3'){throw 'Confira o servidor'}
if(!(Test-Path -LiteralPath $root)){
    New-Item -ItemType Directory -Path $root | Out-Null
    & icacls.exe $root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-19:(OI)(CI)RX'
    if($LASTEXITCODE){throw 'ACL'}
    New-Item -ItemType Directory -Path "$root\dist","$root\var" | Out-Null
    & icacls.exe "$root\var" /grant:r '*S-1-5-19:(OI)(CI)M'
    if($LASTEXITCODE){throw 'ACL var'}
}
function Confirm-B9Hash($path,$expected){
    if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $expected){throw "Hash divergente em $path"}
}
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$wc=[Net.WebClient]::new()
try{
    $pkg="$root\dist\MU-B9-S20.2-3-PTBR-Brasil.zip"
    if(!(Test-Path -LiteralPath $pkg)){
        $src=Join-Path $PSScriptRoot 'origem.txt'
        $url=[IO.File]::ReadAllText($src).Trim()
        if($url -notmatch '^https://mub9-transfer-[a-f0-9]{16}\.s3[.-](us-east-2\.)?amazonaws\.com/cliente\.zip\?'){throw 'Origem diferente'}
        Write-Host 'Recebendo cliente...'
        try{$wc.DownloadFile($url,"$root\download.part")}catch{throw 'Transferencia interrompida'}
        Confirm-B9Hash "$root\download.part" 'F46B438C05FAA91FA89F4A3DF7EFF1C481C1BD74392C1B1430C15B608513DFF2'
        [IO.File]::Move("$root\download.part",$pkg)
        Remove-Item -LiteralPath $src
    }else{Confirm-B9Hash $pkg 'F46B438C05FAA91FA89F4A3DF7EFF1C481C1BD74392C1B1430C15B608513DFF2'}
    Write-Host 'Cliente SHA256 OK'
    if(!(Test-Path "$root\caddy.exe")){
        $wc.DownloadFile('https://github.com/caddyserver/caddy/releases/download/v2.11.9/caddy_2.11.9_windows_amd64.zip',"$root\caddy.zip")
        Confirm-B9Hash "$root\caddy.zip" 'ad93112d335ee687100c4c9f11bced16ca590377976b7fe7883882b9e797e472'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $pack=[IO.Compression.ZipFile]::OpenRead("$root\caddy.zip")
        try{[IO.Compression.ZipFileExtensions]::ExtractToFile($pack.GetEntry('caddy.exe'),"$root\caddy.exe")}finally{$pack.Dispose()}
    }
    Confirm-B9Hash "$root\caddy.exe" '2622E239C79DF700B0EB92CBD950D1EDEE365E155A7859F358F0E55F002DF591'
    Write-Host 'Caddy SHA256 OK'
}finally{$wc.Dispose()}

