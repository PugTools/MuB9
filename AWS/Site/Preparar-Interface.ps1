#requires -Version 5.1
param([string]$Pasta="$env:LOCALAPPDATA\MuB9\AWS\Site20261227",[string]$Versao='PortalB9')
$ErrorActionPreference='Stop'
if($Versao -notmatch '^[a-zA-Z0-9_-]{3,32}$'){throw 'Nome de pasta invalido'}
$dest=Join-Path $Pasta $Versao
if(Test-Path -LiteralPath $dest){throw 'Use um nome novo para a entrega'}
& "$PSScriptRoot\Montar.ps1" -Destino (Join-Path $Pasta 'PublicarB9') | Out-Null
[void][IO.Directory]::CreateDirectory($dest)
$manifest=[ordered]@{}
foreach($file in 'arte2.jpg','arte3.jpg','hard.css','portal.css','hard.js','portal.js','cadastro.html','index.html'){
    $source=Join-Path $Pasta "PublicarB9\www\$file"
    $manifest[$file]=(Get-FileHash -LiteralPath $source).Hash
    Copy-Item -LiteralPath $source -Destination $dest
}
[IO.File]::WriteAllText("$dest\manifest.json",($manifest|ConvertTo-Json),[Text.Encoding]::ASCII)
Copy-Item -LiteralPath "$PSScriptRoot\Atualizar-Interface.ps1" -Destination $dest
Get-ChildItem -LiteralPath $dest | Select-Object Name,Length

