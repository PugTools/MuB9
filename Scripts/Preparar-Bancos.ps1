#requires -Version 5.1
<#
    MUDevs FREE Season 20.2-3. Sem parametros, somente valida os arquivos em memoria.
    -Aplicar cria BattleCore e MuOnline na instancia padrao LOCAL via memoria compartilhada.
    -Aplicar -RetomarVazios exige o mesmo par criado por este script, sem objetos de usuario.
    Nao executa os arquivos originais diretamente, nao gera credenciais e nao configura o SQL.
#>
[CmdletBinding()]
param(
    [switch] $Aplicar,
    [switch] $RetomarVazios
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($RetomarVazios -and -not $Aplicar) { throw '-RetomarVazios exige -Aplicar.' }

$serverPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Server season 20.2-3'
$joinConfig = Join-Path $serverPath 'JoinServer\JoinServer.ini'
$md5Flags = @(Get-Content -LiteralPath $joinConfig | Where-Object { $_ -match '^\s*MD5Encryption\s*=' })
if ($md5Flags.Count -ne 1 -or $md5Flags[0] -notmatch '^\s*MD5Encryption\s*=\s*0\s*$') {
    throw 'Este roteiro exige a configuracao original MD5Encryption = 0 em JoinServer.ini.'
}

# Indices de lotes a partir de zero, validos apenas para os hashes abaixo.
# Os arquivos usam UTF-16LE. O hash e a decodificacao usam os mesmos bytes.
function Read-MuPlan {
    param([string] $Name, [string] $File, [string] $Hash, [int] $PartCount)
    $path = Join-Path (Join-Path $serverPath 'DB') $File
    $bytes = [IO.File]::ReadAllBytes($path)
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $actualHash = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') }
    finally { $sha.Dispose() }
    if ($actualHash -ne $Hash -or $bytes[0] -ne 255 -or $bytes[1] -ne 254) {
        throw "Arquivo diferente da copia analisada. Revise $File antes de continuar."
    }
    $sql = [Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    $parts = [regex]::Split($sql, '(?im)^[\t ]*GO[\t ]*\r?\n')
    if ($parts.Count -ne $PartCount) { throw "Separadores GO inesperados em $File." }
    $battle = $Name -eq 'BattleCore'
    $batches = [Collections.Generic.List[object]]::new()
    $objects = @{}
    $line = 1
    for ($i = 0; $i -lt $parts.Count; $i++) {
        $raw = $parts[$i]
        $firstLine = $line
        $line += [regex]::Matches($raw, '\n').Count + 1
        # A normalizacao serve apenas para conferir os lotes. Enviamos o texto original.
        $check = [regex]::Replace($raw, '(?s)/\*.*?\*/', '')
        $check = [regex]::Replace($check, '(?m)--[^\r\n]*', '').Trim() -replace '\s+', ' '
        if (-not $check) { continue }
        if ($i -eq 0 -or (-not $battle -and $i -eq 1502)) {
            if ($check.TrimEnd(';') -ne "USE [$Name]") { throw "Banco inesperado em $File." }
            continue  # O executor fixa e verifica o banco antes do primeiro lote.
        }
        if ($battle -and $i -le 33) {
            if ($check -notmatch '^IF EXISTS .*\bDROP (CONSTRAINT|TABLE|FUNCTION|PROCEDURE)\b') {
                throw "Bloco inesperado em $File, linha $firstLine."
            }
            continue
        }
        if (-not $battle -and $i -in @(420, 1178, 1504, 1508)) {
            # Conservar apenas a tabela e procedure finais com UseAssingHelper.
            if ($check -notmatch '^(CREATE (TABLE|PROCEDURE)|IF OBJECT_ID).*?(T_WaitPartyMatching|WZ_GetPartyMatchingWaitMemberInfo)') {
                throw "Revisao inesperada em $File, linha $firstLine."
            }
            continue
        }
        if (($battle -and $i -in @(81,84)) -or (-not $battle -and $i -in @(603,606))) {
            # Funcionalidade desligada no JoinServer. O pacote nao traz as extensoes XP_MD5.
            if ($check -notmatch 'CREATE FUNCTION \[dbo\]\.\[UFN_MD5_\w+\].*EXEC master\.\.XP_MD5_') {
                throw "Bloco MD5 inesperado em $File, linha $firstLine."
            }
            continue
        }
        # Os dois DROP de tabelas temporarias sao texto dentro de procedures, nunca
        # executadas na instalacao. Bloquear qualquer outra exclusao de objeto.
        if ($check -match '\bDROP\b' -and -not (
            -not $battle -and $i -in @(222,228) -and
            $check -match '^CREATE PROCEDURE .*DROP TABLE #T_REG_(GUILDLIST|TAXSTT)\b'
        )) { throw "Exclusao inesperada em $File, linha $firstLine." }
        if ($check -match '\b(USE|TRUNCATE|OPENROWSET|OPENDATASOURCE|OPENQUERY|XP_\w+|UFN_MD5_\w+|GRANT|REVOKE|DENY)\b') {
            throw "Instrucao inesperada em $File, linha $firstLine."
        }
        if ($check -match '\bCREATE\s+(PROC(?:EDURE)?|VIEW|TABLE)\s+(?:\[?dbo\]?\.)?\[?([A-Za-z0-9_]+)') {
            $kind = $Matches[1].ToUpperInvariant().Replace('PROCEDURE', 'PROC')
            $objectName = $Matches[2]
            if ($objects.ContainsKey($objectName)) { throw "Objeto duplicado em $Name. $objectName" }
            $objects[$objectName] = $kind
        } elseif ($check -notmatch '^(SET (?:ANSI_(?:NULLS|PADDING)|QUOTED_IDENTIFIER) (?:ON|OFF);?$|INSERT \[dbo\]\.\[DefaultClassType\]|ALTER TABLE .+\bADD\b|EXEC sys\.sp_addextendedproperty\b|IF COL_LENGTH|IF NOT EXISTS.*ALTER TABLE .+\bADD\b)') {
            throw "Lote nao reconhecido em $File, linha $firstLine."
        }
        if (-not $battle -and $i -in @(1507,1511) -and $check -notmatch '\bUseAssingHelper\b') {
            throw 'Coluna da revisao final ausente.'
        }
        $batches.Add([pscustomobject]@{ Line = $firstLine; Sql = $raw })
    }
    $tables = @($objects.Values | Where-Object { $_ -eq 'TABLE' }).Count
    $procs  = @($objects.Values | Where-Object { $_ -eq 'PROC' }).Count
    $views  = @($objects.Values | Where-Object { $_ -eq 'VIEW' }).Count
    $signature = "$($batches.Count)/$tables/$procs/$views"
    $expected = if ($battle) { '103/10/15/0' } else { '1508/126/200/2' }
    if ($signature -ne $expected) { throw "Plano inesperado de $Name. Resultado $signature, esperado $expected." }
    Write-Host "$Name - SHA-256 OK, $($batches.Count) lotes, $tables tabelas, $procs procedures, $views views."
    return [pscustomobject]@{
        Name = $Name; File = $File; Batches = $batches; Tables = $tables; Procs = $procs; Views = $views
    }
}

$plans = @(
    Read-MuPlan 'BattleCore' 'BattleCore DB Create Script.sql' 'D8C700A2A738D4D382D636354C33D90B4351B9AFA929337F6212FDE97D0010FC' 140
    Read-MuPlan 'MuOnline' 'MuOnline Create Script.sql' '3A87FA689F63F03F5BCF0365CBA6F7D02C57326E3CEEB68BFB24BCECC30998CE' 1516
)
Write-Host 'MD5Encryption=0. As duas funcoes opcionais UFN_MD5 de cada banco foram excluidas do plano.'
Write-Warning 'O pacote nao cria todas as tabelas usadas por rotinas especiais de BattleCore. Nao ative essas rotinas sem validar o esquema.'
if (-not $Aplicar) {
    Write-Host 'Validacao offline concluida. Nenhuma conexao SQL foi tentada. Para instalar em bancos novos, use -Aplicar.'
    return
}

if (-not [Environment]::Is64BitProcess) { throw 'Use o Windows PowerShell de 64 bits.' }
$sqlService = Get-Service -Name MSSQLSERVER -ErrorAction SilentlyContinue
if (-not $sqlService -or $sqlService.Status -ne 'Running') { throw 'MSSQLSERVER ainda nao esta em execucao. Nenhum banco alterado.' }
$reg = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server'
$instance = (Get-ItemProperty -LiteralPath "$reg\Instance Names\SQL").MSSQLSERVER
foreach ($protocol in 'Tcp','Np','Sm') {
    $enabled = (Get-ItemProperty -LiteralPath "$reg\$instance\MSSQLServer\SuperSocketNetLib\$protocol").Enabled
    if (($protocol -eq 'Sm') -ne ($enabled -eq 1)) { throw "Revise o protocolo SQL $protocol. Nenhum banco alterado." }
}

function Invoke-MuSql {
    param([string] $Sql, [switch] $Scalar)
    $command = $connection.CreateCommand()
    try {
        $command.CommandText = $Sql
        $command.CommandTimeout = 90
        if ($null -ne $transaction) { $command.Transaction = $transaction }
        if ($Scalar) { return $command.ExecuteScalar() }
        [void] $command.ExecuteNonQuery()
    } finally { $command.Dispose() }
}

$connection = [Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=master;Integrated Security=SSPI;Connect Timeout=8;Pooling=False;Enlist=False;Application Name=MUDevs local 20.2-3')
$transaction = $null
$stage = 'conexao local com a instancia padrao'
$created = [Collections.Generic.List[string]]::new()
$marker = 'MUDevs_Local_20_2_3_Pair'
try {
    $connection.Open()
    $stage = 'verificacao do transporte e da instancia'
    $ok = Invoke-MuSql -Scalar -Sql @'
SELECT CASE WHEN CONNECTIONPROPERTY('net_transport') = N'Shared memory'
                 AND SERVERPROPERTY('InstanceName') IS NULL
                 AND SERVERPROPERTY('IsIntegratedSecurityOnly') = 1
                 AND HAS_PERMS_BY_NAME(NULL, NULL, 'VIEW ANY DATABASE') = 1
            THEN 1 ELSE 0 END;
'@
    if ($ok -ne 1) { throw 'Confirme a instancia padrao, a memoria compartilhada, a autenticacao exclusiva Windows e a visibilidade dos bancos.' }
    $stage = 'verificacao de bancos existentes'
    $existing = Invoke-MuSql -Scalar -Sql "SELECT COUNT(*) FROM sys.databases WHERE name IN (N'BattleCore', N'MuOnline');"
    if ($RetomarVazios) {
        if ($existing -ne 2) { throw 'A retomada exige que os dois bancos existam.' }
    } else {
        if ($existing -ne 0) { throw 'BattleCore ou MuOnline ja existe. Nenhum banco existente sera reutilizado automaticamente.' }
        # CREATE DATABASE exige autocommit. Nunca excluir bancos em caso de falha.
        foreach ($plan in $plans) {
            $stage = "criacao de $($plan.Name)"
            Invoke-MuSql "CREATE DATABASE [$($plan.Name)];"
            $created.Add($plan.Name)
        }
        $stage = 'identificacao do par de bancos novos'
        $pair = [guid]::NewGuid().ToString('D')
        $transaction = $connection.BeginTransaction()
        foreach ($plan in $plans) {
            Invoke-MuSql "USE [$($plan.Name)]; EXEC sys.sp_addextendedproperty @name=N'$marker', @value=N'$pair';"
        }
        $transaction.Commit()
        $transaction.Dispose()
        $transaction = $null
    }

    $stage = 'verificacao de propriedade, identificacao e ausencia de objetos'
    Invoke-MuSql 'SET XACT_ABORT ON;'
    $transaction = $connection.BeginTransaction()
    $pairCheck = $null
    foreach ($plan in $plans) {
        $name = $plan.Name
        Invoke-MuSql "USE [$name];"
        $stamp = Invoke-MuSql -Scalar -Sql @"
SELECT CONVERT(nvarchar(100), value) FROM sys.extended_properties
WHERE class = 0 AND name = N'$marker' AND DB_NAME() = N'$name'
  AND EXISTS (SELECT 1 FROM sys.databases WHERE database_id = DB_ID()
              AND owner_sid = SUSER_SID() AND state = 0 AND source_database_id IS NULL)
  AND NOT EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0);
"@
        if (-not ($stamp -is [string]) -or $stamp -notmatch '^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$' -or
            ($null -ne $pairCheck -and $stamp -ne $pairCheck) -or (-not $RetomarVazios -and $stamp -ne $pair)) {
            throw "$name nao pertence ao mesmo par vazio criado por este script para este usuario."
        }
        $pairCheck = $stamp
    }
    foreach ($plan in $plans) {
        $name = $plan.Name
        $stage = "selecao de $name"
        Invoke-MuSql "USE [$name];"
        if ((Invoke-MuSql -Scalar -Sql 'SELECT DB_NAME();') -ne $name) { throw "Contexto incorreto de $name." }
        foreach ($batch in $plan.Batches) {
            $stage = "$($plan.File), lote iniciado na linha $($batch.Line)"
            Invoke-MuSql -Sql $batch.Sql
        }
        $stage = "validacao dos objetos de $name"
        $ok = Invoke-MuSql -Scalar -Sql @"
SELECT CASE WHEN (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0) = $($plan.Tables)
             AND (SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped = 0) = $($plan.Procs)
             AND (SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped = 0) = $($plan.Views)
            THEN 1 ELSE 0 END;
"@
        if ($ok -ne 1) { throw "Contagem divergente em $name." }
    }
    $stage = 'validacao dos dados iniciais e das revisoes finais de MuOnline'
    $ok = Invoke-MuSql -Scalar -Sql @'
SELECT CASE WHEN DB_NAME() = N'MuOnline'
  AND COL_LENGTH(N'dbo.T_WaitPartyMatching', N'UseAssingHelper') IS NOT NULL
  AND OBJECT_DEFINITION(OBJECT_ID(N'dbo.WZ_GetPartyMatchingWaitMemberInfo')) LIKE N'%UseAssingHelper%'
  AND COL_LENGTH(N'dbo.EventSantaClaus', N'RewardDate') IS NOT NULL
  AND COL_LENGTH(N'dbo.EventEntryLimit', N'EntryMazeOfDimensions') IS NOT NULL
  AND OBJECT_ID(N'dbo.DeathExpRecovery', N'U') IS NOT NULL
  AND (SELECT COUNT(*) FROM dbo.MEMB_INFO) = 0
  AND (SELECT COUNT(*) FROM dbo.DefaultClassType) = 15
  AND (SELECT COUNT(*) FROM dbo.MuCastle_DATA) = 1
  AND (SELECT COUNT(*) FROM dbo.MuCastle_NPC) = 10
  AND (SELECT COUNT(*) FROM dbo.T_ARCA_BATTLE_PROC_STATE) = 1
  THEN 1 ELSE 0 END;
'@
    if ($ok -ne 1) { throw 'O esquema final ou os dados iniciais divergiram do pacote.' }
    $stage = 'confirmacao da transacao de esquema e dados dos dois bancos'
    $transaction.Commit()
    Write-Host 'BattleCore e MuOnline preparados e verificados. Nenhuma conta de jogo foi criada.'
} catch {
    $detail = $_.Exception.Message
    $outcome = 'Nenhum banco foi removido.'
    if ($null -ne $transaction) {
        try {
            $transaction.Rollback()
            $outcome += ' Transacao revertida. Os bancos criados fora dela foram mantidos.'
        } catch {
            $outcome += ' Nao foi possivel confirmar a reversao. Confira o estado dos bancos antes de prosseguir.'
        }
    }
    if ($created.Count) { $outcome += " Criados nesta execucao: $($created -join ', ')." }
    throw "Falha em $stage. $detail $outcome"
} finally {
    if ($null -ne $transaction) { $transaction.Dispose() }
    $connection.Dispose()
}
