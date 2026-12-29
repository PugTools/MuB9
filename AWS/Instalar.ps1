#requires -Version 5.1
#requires -RunAsAdministrator
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
Set-StrictMode -Version Latest
$marker='C:\ProgramData\MuB9-Deploy'
if($PSScriptRoot -ine 'C:\MuB9' -or (Get-CimInstance Win32_OperatingSystem).ProductType -ne 3 -or (Get-Content "$marker\origem.txt" -Raw).Trim() -ne 'MU-B9-WIN2022-OHIO'){throw 'Somente na nova maquina Lightsail'}
Set-Location -LiteralPath $PSScriptRoot
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$expectedIp=(Get-Content '.\B9-DESTINO-AWS.txt' -Raw).Trim()
if(([string](Invoke-RestMethod 'https://checkip.amazonaws.com/' -TimeoutSec 15)).Trim() -ne $expectedIp){throw 'IP estatico divergente'}
if(!(Test-Path 'Bancos\MuOnline.bak') -or !(Test-Path 'Bancos\BattleCore.bak')){throw 'Entrega sem bancos'}
$server=Join-Path $PSScriptRoot 'Server season 20.2-3'
function Confirm-B9Microsoft($File){
    $sig=Get-AuthenticodeSignature -LiteralPath $File
    if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation,'){throw "Verifique a assinatura Microsoft de $File"}
}
function Invoke-B9Setup($File,$Options){
    Confirm-B9Microsoft $File
    $p=Start-Process -FilePath $File -ArgumentList $Options -WorkingDirectory (Split-Path $File -Parent) -PassThru -Wait -WindowStyle Hidden
    if($p.ExitCode -in 3010,1641){throw 'Reinicie o Windows e retome Instalar.ps1'}
    if($p.ExitCode -ne 0){throw "Instalador $File retornou $($p.ExitCode)"}
}
function Invoke-B9Tabela([string]$Sql){
    $cmd=$cn.CreateCommand()
    try{
        $cmd.CommandText=$Sql
        $cmd.CommandTimeout=300
        $table=[Data.DataTable]::new()
        $table.Load($cmd.ExecuteReader())
        return ,$table
    }finally{$cmd.Dispose()}
}
function Invoke-B9Sql([string]$Sql){
    $cmd=$cn.CreateCommand()
    try{$cmd.CommandText=$Sql;$cmd.CommandTimeout=300;[void]$cmd.ExecuteNonQuery()}finally{$cmd.Dispose()}
}
$mgrDir=Join-Path $env:APPDATA 'server-manager'
$profile=Join-Path $mgrDir 'processes.json'
Write-Host 'Conferindo runtime Microsoft x64...'
if((Test-Path $profile) -and (Get-FileHash $profile).Hash -ne (Get-FileHash 'Scripts\processes.json').Hash){throw 'Perfil existente do Manager, sem sobrescrita'}
if(!(Test-Path 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64')){
    Invoke-B9Setup "$server\Runtime INSTALL\VC_redist.x64.exe" '/install /quiet /norestart'
}
if(!(Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue)){
    Write-Host 'Instalando SQL Server 2022 Express local. Esta etapa demora alguns minutos.'
    if(Get-Service -Name 'MSSQL$*' -ErrorAction SilentlyContinue){throw 'Outra instancia SQL encontrada'}
    $sfx=Join-Path $marker 'SQLEXPR_x64_ENU.exe'
    if(!(Test-Path "$marker\sql-ready.txt")){
        $sfx=Join-Path $marker 'SQL2022-ENU.exe'
        if(!(Test-Path $sfx)){Invoke-WebRequest -UseBasicParsing -Uri 'https://download.microsoft.com/download/3/8/d/38de7036-2433-4207-8eae-06e247e17b25/SQLEXPR_x64_ENU.exe' -OutFile $sfx -TimeoutSec 600}
    }elseif((Get-FileHash $sfx).Hash -ne (Get-Content "$marker\sql-ready.txt" -Raw).Trim()){throw 'Instalador SQL alterado'}
    $media=Join-Path $marker 'SQL2022'
    if(!(Test-Path "$media\SETUP.EXE")){Invoke-B9Setup $sfx "/Q /X:$media"}
    $setup=Join-Path $media 'SETUP.EXE'
    if((Get-Item -LiteralPath $setup).VersionInfo.ProductMajorPart -ne 16){throw 'A midia deve ser SQL Server 2022'}
    $account=[Security.Principal.WindowsIdentity]::GetCurrent().Name
    $opts='/Q /ACTION=Install /FEATURES=SQLEngine /INSTANCENAME=MSSQLSERVER /SQLCOLLATION=Latin1_General_CI_AS /SQLSYSADMINACCOUNTS="'+$account+'" /TCPENABLED=0 /NPENABLED=0 /SQLSVCSTARTUPTYPE=Automatic /BROWSERSVCSTARTUPTYPE=Disabled /IACCEPTSQLSERVERLICENSETERMS'
    Invoke-B9Setup $setup $opts
}
if(!(Get-OdbcDriver -Name 'ODBC Driver 17 for SQL Server' -Platform '64-bit' -ErrorAction SilentlyContinue)){
    Write-Host 'Instalando ODBC 17 x64...'
    $odbc=Get-ChildItem -LiteralPath "$marker\SQL2022" -Filter 'MSODBCSQL.MSI' -Recurse -File|Where-Object FullName -match '\\x64\\'|Select-Object -First 1
    if(!$odbc){throw 'Ausente ODBC 17 x64 da midia do SQL Server'}
    Confirm-B9Microsoft $odbc.FullName
    $o=Start-Process -FilePath "$env:SystemRoot\System32\msiexec.exe" -ArgumentList ('/i "'+$odbc.FullName+'" IACCEPTMSODBCSQLLICENSETERMS=YES /qn /norestart') -Wait -PassThru -WindowStyle Hidden
    if($o.ExitCode -ne 0){throw "ODBC retornou $($o.ExitCode)"}
}
$cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=master;Integrated Security=SSPI;Connect Timeout=15;Pooling=False;Application Name=MU B9 implantacao')
try{
    Write-Host 'Conferindo SQL, memoria compartilhada e bancos...'
    $cn.Open()
    $info=(Invoke-B9Tabela "SELECT CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultBackupPath')) as B,CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultDataPath')) as D,CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultLogPath')) as L WHERE SERVERPROPERTY('InstanceName') IS NULL AND SERVERPROPERTY('IsIntegratedSecurityOnly')=1 AND CONVERT(int,SERVERPROPERTY('ProductMajorVersion'))=16 AND CONVERT(nvarchar(64),CONNECTIONPROPERTY('net_transport'))=N'Shared memory'").Rows
    if($info.Count -ne 1){throw 'SQL local divergente'}
    $sqlToRun=@{}
    foreach($db in 'MuOnline','BattleCore'){
        $src="$PSScriptRoot\Bancos\$db.bak"
        $hash=(Get-FileHash $src).Hash
        $done="$marker\$db.concluido"
        if((Invoke-B9Tabela "SELECT 1 FROM sys.databases WHERE name=N'$db'").Rows.Count){
            if((Test-Path $done) -and (Get-Content $done -Raw).Trim() -ceq $hash){continue}
            throw "O banco $db ja existe. Nao sera substituido."
        }
        $dest=Join-Path $info[0].B "mu-b9-$db.bak"
        if(!(Test-Path $dest)){[IO.File]::Copy($src,$dest,$false)}
        if((Get-FileHash $dest).Hash -cne $hash){throw 'Copia SQL diferente'}
        $file=$dest.Replace("'","''")
        $header=(Invoke-B9Tabela "RESTORE HEADERONLY FROM DISK=N'$file'").Rows
        if($header.Count -ne 1 -or $header[0].DatabaseName -cne $db -or $header[0].BackupType -ne 1 -or !$header[0].HasBackupChecksums){throw 'Base ou checksum divergente'}
        Invoke-B9Sql "RESTORE VERIFYONLY FROM DISK=N'$file' WITH CHECKSUM"
        $list=(Invoke-B9Tabela "RESTORE FILELISTONLY FROM DISK=N'$file'").Rows
        if($list.Count -ne 2 -or @($list|Where-Object Type -eq 'D').Count -ne 1 -or @($list|Where-Object Type -eq 'L').Count -ne 1){throw 'Layout inesperado dos arquivos SQL'}
        $moves=foreach($row in $list){
            $target=if($row.Type -eq 'D'){Join-Path $info[0].D "$db.mdf"}else{Join-Path $info[0].L "$($db)_log.ldf"}
            if(Test-Path -LiteralPath $target){throw "Arquivo existente para $db"}
            "MOVE N'"+$row.LogicalName.Replace("'","''")+"' TO N'"+$target.Replace("'","''")+"'"
        }
        $sqlToRun[$db]="RESTORE DATABASE [$db] FROM DISK=N'$file' WITH CHECKSUM,RECOVERY,"+($moves -join ',')
    }
    foreach($db in 'MuOnline','BattleCore'){
        if($sqlToRun.ContainsKey($db)){
            Write-Host "Restaurando $db com checksum..."
            Invoke-B9Sql $sqlToRun[$db]
            Set-Content "$marker\$db.concluido" (Get-FileHash "Bancos\$db.bak").Hash -Encoding Ascii
        }
    }
}finally{$cn.Dispose()}
& "$PSScriptRoot\Scripts\Configurar-ODBC.ps1" -Criar
[void][IO.Directory]::CreateDirectory($mgrDir)
if(!(Test-Path $profile)){[IO.File]::Copy("$PSScriptRoot\Scripts\processes.json",$profile,$false)}
foreach($d in 'Hard\Dados\Desafios','Hard\Dados\Joias','Hard\Dados\PontosMaster','Monitoramento\Economia','Distribuicao'){[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot $d))}
& "$PSScriptRoot\Jogo.ps1" -Aplicar
$atalho=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Iniciar MU B9.lnk'
if(!(Test-Path -LiteralPath $atalho)){
    $s=(New-Object -ComObject WScript.Shell).CreateShortcut($atalho)
    $s.TargetPath="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $s.Arguments='-NoProfile -ExecutionPolicy RemoteSigned -NoExit -File C:\MuB9\Iniciar.ps1'
    $s.WorkingDirectory=$PSScriptRoot
    $s.Save()
}
& "$PSScriptRoot\Iniciar.ps1"
