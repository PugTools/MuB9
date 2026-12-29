#requires -Version 5.1
# Copia somente a interface do jogador. Servicos e bancos ficam em execucao.
$ErrorActionPreference='Stop'
if($env:COMPUTERNAME -ne 'EC2AMAZ-AVPAHL3'){throw 'Confira o servidor'}
$root='C:\B9Web'
$www=Join-Path $root 'www'
$files='arte2.jpg','arte3.jpg','hard.css','portal.css','hard.js','portal.js','cadastro.html','index.html'
$manifest=Get-Content -LiteralPath "$PSScriptRoot\manifest.json" -Raw | ConvertFrom-Json
if((Get-Service B9Https).Status -ne 'Running' -or (Get-Service B9Jogadores).Status -ne 'Running'){throw 'Verifique o site'}
if((Get-Item -LiteralPath $www).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verifique o destino'}
foreach($file in $files){
    $source=Join-Path $PSScriptRoot $file
    $target=Join-Path $www $file
    if((Get-Item -LiteralPath $target).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Destino invalido'}
    if((Get-FileHash -LiteralPath $source).Hash -cne $manifest.$file){throw "Falha na transferencia de $file"}
}
$main=[IO.File]::ReadAllText("$PSScriptRoot\hard.js")
if(!$main.Contains('inicioB9') -or $main.Contains('/encerrar') -or $main.Contains('127.0.0.1')){throw 'Versao incorreta'}
foreach($file in $files){
    $source=Join-Path $PSScriptRoot $file
    $target=Join-Path $www $file
    if((Get-FileHash -LiteralPath $target).Hash -cne $manifest.$file){
        $temp=Join-Path $root ([guid]::NewGuid().ToString('N')+'.stage')
        [IO.File]::Copy($source,$temp)
        [IO.File]::SetLastWriteTimeUtc($temp,[DateTime]::UtcNow)
        [IO.File]::Replace($temp,$target,[NullString]::Value)
    }
    if((Get-FileHash -LiteralPath $target).Hash -cne $manifest.$file){throw "Verifique $file"}
    Write-Host "OK $file"
}
Get-Service B9Jogadores,B9Https|Format-Table Status,Name

