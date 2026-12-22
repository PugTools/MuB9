#requires -Version 5.1
<#
    Por padrao somente verifica o DSN de usuario e, se estiver correto, testa o SQL local.
    -Criar adiciona o DSN MuOnline no perfil atual sem substituir outro DSN.
#>
[CmdletBinding()]
param([switch] $Criar)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not [Environment]::Is64BitProcess) { throw 'Use o Windows PowerShell de 64 bits.' }
$dsn = 'MuOnline'
$root = Join-Path (Split-Path -Parent $PSScriptRoot) 'Server season 20.2-3'
foreach ($app in 'ConnectServer','DataServer','EXDataServer','JoinServer') {
    $ini = Get-Content -LiteralPath (Join-Path $root "$app\$app.ini")
    if (@($ini | Where-Object { $_ -match "^\s*$($app)ODBC\s*=\s*MuOnline\s*$" }).Count -ne 1) {
        throw "ODBC diferente em $app. Revise o INI."
    }
}
foreach ($key in 'HKCU:\SOFTWARE\Microsoft\MSSQLServer\Client\ConnectTo','HKLM:\SOFTWARE\Microsoft\MSSQLServer\Client\ConnectTo') {
    if ((Test-Path -LiteralPath $key) -and ((Get-Item -LiteralPath $key).GetValueNames() -contains '(local)')) {
        $aliasLocal = (Get-Item -LiteralPath $key).GetValue('(local)')
        if ($key -ne 'HKLM:\SOFTWARE\Microsoft\MSSQLServer\Client\ConnectTo' -or $aliasLocal -cne 'DBNMPNTW,\\.\pipe\sql\query') {
            throw 'Existe um alias para (local) diferente do canal local autorizado. Revise o destino antes de continuar.'
        }
    }
}
$driver = 'ODBC Driver 17 for SQL Server'
$destination = 'lpc:(local)'
$installed = Get-OdbcDriver -Name $driver -Platform '64-bit' -ErrorAction SilentlyContinue
if (-not $installed) { throw 'ODBC Driver 17 for SQL Server x64 ausente. Confira a instalacao do SQL Server Express.' }
$dll = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\ODBC\ODBCINST.INI\$driver").Driver
$path = 'HKCU:\Software\ODBC\ODBC.INI\MuOnline'
$dsns = @(Get-OdbcDsn | Where-Object { $_.Name -eq $dsn })
if (-not $dsns.Count -and $Criar) {
    if (Test-Path -LiteralPath $path) { throw 'Chave ODBC ja existente. Nada sera sobrescrito.' }
    $settings = @("Server=$destination",'Database=MuOnline','Trusted_Connection=Yes')
    Add-OdbcDsn -Name $dsn -DsnType User -Platform '64-bit' -DriverName $driver -SetPropertyValue $settings
    Write-Host 'DSN de usuario MuOnline criado. Autenticacao integrada do Windows.'
    $dsns = @(Get-OdbcDsn | Where-Object { $_.Name -eq $dsn })
}
if (-not $dsns.Count) { throw 'DSN ausente. Para criar no perfil atual use -Criar.' }
if (@($dsns | Where-Object { $_.DsnType -ne 'User' -or $_.DriverName -ne $driver }).Count -gt 0 -or
    -not (Test-Path -LiteralPath $path)) { throw 'Existe outro DSN MuOnline. Nada foi substituido.' }
$data = Get-ItemProperty -LiteralPath $path
if ($data.Server -ne $destination -or $data.Driver -ne $dll -or $data.Database -ne $dsn -or $data.Trusted_Connection -notin @('Yes','1')) {
    throw 'O DSN existente tem parametros diferentes. Nenhuma alteracao efetuada.'
}
if ($data.PSObject.Properties.Name -contains 'Address' -and $data.Address) { throw 'O DSN tem um endereco alternativo.' }
Write-Host "DSN MuOnline / $driver / $destination / Windows verificado no perfil atual."
$service = Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
if (-not $service -or $service.Status -ne 'Running') { throw 'Teste ODBC pendente. O servico MSSQLSERVER nao esta ativo.' }
$reg = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server'
$instance = (Get-ItemProperty -LiteralPath "$reg\Instance Names\SQL").MSSQLSERVER
foreach ($protocol in 'Tcp','Np','Sm') {
    $enabled = (Get-ItemProperty -LiteralPath "$reg\$instance\MSSQLServer\SuperSocketNetLib\$protocol").Enabled
    if (($protocol -eq 'Sm') -ne ($enabled -eq 1)) { throw "Revisar protocolo $protocol do SQL antes de testar." }
}
$cn = [Data.Odbc.OdbcConnection]::new('DSN=MuOnline;')
try {
    $cn.Open()
    $cmd = $cn.CreateCommand()
    try {
        $cmd.CommandTimeout = 10
        $cmd.CommandText = @"
SELECT CASE WHEN CONNECTIONPROPERTY('net_transport') = 'Shared memory'
 AND SERVERPROPERTY('InstanceName') IS NULL AND DB_NAME() = 'MuOnline'
 AND SERVERPROPERTY('IsIntegratedSecurityOnly') = 1
 AND OBJECT_ID('dbo.MEMB_INFO','U') IS NOT NULL AND OBJECT_ID('dbo.Character','U') IS NOT NULL
 AND DB_ID('BattleCore') IS NOT NULL THEN 1 ELSE 0 END
"@
        if ($cmd.ExecuteScalar() -ne 1) { throw 'Conexao, transporte ou bancos ainda nao validados.' }
        Write-Host 'ODBC x64 OK. Memoria compartilhada, MuOnline, MEMB_INFO, Character e BattleCore confirmados.'
    } finally { $cmd.Dispose() }
} finally { $cn.Dispose() }
