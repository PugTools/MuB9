#requires -Version 5.1
$ErrorActionPreference='Stop'
$target=Join-Path (Split-Path -Parent $PSScriptRoot) 'Hard\Dados'
[void][IO.Directory]::CreateDirectory($target)
$user=Read-Host 'Login local que recebera acesso administrativo por 15 minutos'
if ($user -notmatch '^[a-zA-Z0-9]{4,10}$'){throw 'Login invalido'}
Add-Type -AssemblyName System.Security
[byte[]]$random=New-Object byte[] 16
$rng=[Security.Cryptography.RandomNumberGenerator]::Create()
try{$rng.GetBytes($random)}finally{$rng.Dispose()}
$code=[BitConverter]::ToString($random).Replace('-','').ToLowerInvariant()
$sha=[Security.Cryptography.SHA256]::Create()
try{$digest=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($code)))}finally{$sha.Dispose()}
$exp=[DateTime]::UtcNow.AddMinutes(3).Ticks
$bytes=[Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes("$user|$exp|$digest"),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
$auth=Join-Path $target 'autorizacao.bin'
if(Test-Path -LiteralPath $auth){
 [IO.File]::Move($auth,(Join-Path $target ('invalidado-'+[guid]::NewGuid().ToString('N')+'.bin')))
}
[IO.File]::WriteAllBytes($auth,$bytes)
Write-Host 'Use com sua senha no portal. Validade de tres minutos, uso unico. Nao compartilhe.'
Write-Host $code
[void](Read-Host 'Pressione Enter para fechar')
