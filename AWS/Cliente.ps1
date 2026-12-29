#requires -Version 5.1
[CmdletBinding()]
param([string]$Arquivo,[switch]$Preparar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$dist=Join-Path $root 'Distribuicao'
$base=Join-Path $dist 'MU-B9-S20.2-3-PTBR-Rede-local.zip'
$cache=Join-Path $env:LOCALAPPDATA 'MuB9\AWS\Cliente-3.136.153.127'
$dest=Join-Path $cache 'MU B9'
$devs=Join-Path $dest 'mu.devs'
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
if($Preparar){
    if(Test-Path -LiteralPath $cache){throw 'Pasta existente, nao sobrescrever.'}
    if((Get-FileHash -LiteralPath $base).Hash -ne 'C4A91970CB6002C9537B3A9B716189D3252EC1E649F62AE0FACE32D92ADC221D'){throw 'Pacote LAN alterado'}
    [void][IO.Directory]::CreateDirectory($cache)
    [IO.Compression.ZipFile]::ExtractToDirectory($base,$cache)
    if(!(Test-Path -LiteralPath "$dest\main.exe") -or !(Test-Path -LiteralPath $devs)){throw 'Layout do cliente incorreto'}
    # Guarde o perfil LAN e seu guia fora da pasta que sera compactada.
    [IO.File]::Move($devs,(Join-Path $cache 'perfil-lan.original'))
    [IO.File]::Move((Join-Path $dest 'Guia-MU-B9.html'),(Join-Path $cache 'guia-lan.original'))
    $html='<!doctype html><html lang="pt-BR"><meta charset="utf-8"><title>MU B9 | Brasil</title><h1>MU B9</h1><p>Season 20.2-3 | PT-BR</p><p>Extraia a pasta inteira e abra <strong>1 - StartGame.exe</strong>. Selecione o mundo normal e entre com a sua conta do jogo.</p><p>O servidor fica na AWS e aceita conex&otilde;es pela internet via IPv4. Mantenha o arquivo mu.devs na mesma pasta do main.exe.</p></html>'
    [IO.File]::WriteAllText("$dest\Guia-MU-B9.html",$html,[Text.UTF8Encoding]::new($false))
    'Cliente preparado. Falta o perfil do gerador.'
    return
}
if(!$Arquivo){throw 'Informe o arquivo gerado para 3.136.153.127 e 44405'}
$entry=Get-Item -LiteralPath $Arquivo
$old=Get-Item -LiteralPath (Join-Path $cache 'perfil-lan.original')
if($entry.Name -notmatch '^mu( \(\d+\))?\.devs$' -or $entry.Length -ne $old.Length -or $entry.LastWriteTime -lt [datetime]'2026-12-26T18:10:00' -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Confirme a origem, data e formato do mu.devs baixado.'}
$hash=(Get-FileHash -LiteralPath $entry.FullName).Hash
foreach($arquivoAntigo in @($old.FullName,(Join-Path $root 'mu.devs'))){if((Get-FileHash -LiteralPath $arquivoAntigo).Hash -eq $hash){throw 'Perfil antigo detectado'}}
if(Test-Path -LiteralPath $devs){throw 'O perfil de destino ja existe. Nao foi sobrescrito.'}
$saida=Join-Path $dist 'MU-B9-S20.2-3-PTBR-Brasil.zip'
if(Test-Path -LiteralPath $saida){throw 'ZIP Brasil ja existe.'}
[IO.File]::Copy($entry.FullName,$devs,$false)
[IO.Compression.ZipFile]::CreateFromDirectory($dest,$saida,[IO.Compression.CompressionLevel]::Fastest,$true)
$archive=[IO.Compression.ZipFile]::OpenRead($saida)
try{
    if($archive.Entries|Where-Object {$_.FullName -match '(?i)\.(bak|sql|dpapi|pfx|pem|key|mdf|ldf)$|(^|[/\\])(Server Manager|JoinServer|PortalHard|MuEditor|DataServer|GameServer)'} ){throw 'Conteudo indevido, nao distribuir'}
    if(@($archive.Entries|Where-Object Name -eq 'mu.devs').Count -ne 1){throw 'Perfil repetido ou ausente'}
    $f=($archive.Entries|Where-Object { $_.FullName.Replace('\','/') -eq 'MU B9/mu.devs' }).Open()
    try{if((Get-FileHash -InputStream $f).Hash -ne $hash){throw 'Perfil divergente'}}finally{$f.Dispose()}
}finally{$archive.Dispose()}
[IO.File]::WriteAllText("$saida.sha256",(Get-FileHash -LiteralPath $saida).Hash+'  '+[IO.Path]::GetFileName($saida),[Text.Encoding]::ASCII)
"Cliente montado. Validar o login antes de distribuir: $saida"
