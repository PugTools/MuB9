# Compila somente os fontes listados do laboratorio. Sem SQL, HTTP ou elevacao.
$ErrorActionPreference = 'Stop'
$local = $PSScriptRoot
$compilador = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$fontes = @('Modelo.cs','Motor.cs','Vip.cs','Bens.cs','Recompensas.cs','Guildas.cs','Testes.cs') |
    ForEach-Object { (Get-Item -LiteralPath (Join-Path $local $_)).FullName }
$pasta = Join-Path $local ('Execucoes\teste-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($pasta)
$binario = Join-Path $pasta 'Testes.exe'
$log = Join-Path $pasta 'resultado.txt'
$inventario = @($fontes) + @((Join-Path $local 'limites.json'),(Join-Path $local '..\regras.json'),$PSCommandPath)
Get-FileHash -LiteralPath $inventario -Algorithm SHA256 |
    Select-Object @{Name='Nome';Expression={[IO.Path]::GetFileName($_.Path)}},Hash |
    Export-Csv -LiteralPath (Join-Path $pasta 'fontes.csv') -NoTypeInformation -Encoding UTF8
& $compilador /nologo /target:exe /warn:4 /warnaserror+ /checked+ /reference:System.Web.Extensions.dll "/out:$binario" @fontes
if ($LASTEXITCODE -ne 0) { throw 'Falha de compilacao' }
Write-Output "Registro $log"
$utf8 = [Text.UTF8Encoding]::new($false)
$anterior = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = $utf8
    & $binario $local | ForEach-Object {
        [IO.File]::AppendAllText($log, $_ + [Environment]::NewLine, $utf8)
        Write-Output $_
    }
    if ($LASTEXITCODE -ne 0) { throw "Teste falhou. Consulte $log" }
} finally {
    [Console]::OutputEncoding = $anterior
}
