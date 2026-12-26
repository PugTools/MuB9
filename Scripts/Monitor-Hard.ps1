#requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$UmaVez,
    [switch]$SemBackup,
    [ValidateRange(0,1440)][int]$Ciclos=0,
    [switch]$SemSincronizacao,
    [ValidateRange(1,1440)][int]$IntervaloCatalogosMinutos=10,
    [ValidateRange(15,86400)][int]$IntervaloSegundos=60,
    [ValidateRange(2,3650)][int]$RetencaoDias=14,
    [ValidateRange(1,100)][int]$AlertaCpu=90,
    [ValidateRange(1,100)][int]$AlertaRam=90,
    [ValidateRange(1,10240)][int]$MinimoLivreGB=10,
    [ValidateRange(1,100)][int]$AlertaMonstros=95,
    [switch]$SemColetaZen,
    [ValidateRange(1,1440)][int]$IntervaloZenMinutos=10,
    [ValidateScript({$_ -gt 0})][long]$AlertaVariacaoZen=100000000
)
# O modo contínuo verifica backups, sincroniza os catálogos e mede o saldo global de Zen.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path -Parent $PSScriptRoot
$srv=Join-Path $root 'Server season 20.2-3'
$folder=Join-Path $root 'Monitoramento'
$backupRoot=Join-Path $root 'Backup\Hard'
$utf8=[Text.UTF8Encoding]::new($false)
$components='DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS'

function Get-HardPort([string]$File,[string]$Key) {
    $lines=@(Get-Content -LiteralPath $File | Where-Object { $_ -match "^\s*$([regex]::Escape($Key))\s*=" })
    if ($lines.Count -ne 1) { throw 'Campo de porta ausente ou duplicado.' }
    $port=[int]$lines[0].Split('=',2)[1].Trim()
    if ($port -le 0 -or $port -gt 65535) { throw 'Porta inválida.' }
    return $port
}

function Get-HardComponent([string]$Name) {
    $exe="$Name.exe"
    $config=Join-Path $srv "$Name\$Name.ini"
    $key=$Name+'Port'
    if ($Name -in 'GameServer','GameServerCS') {
        $exe='GameServer.exe'
        $config=Join-Path $srv "$Name\DATA\GameServerInfo - Common.dat"
        $key='ServerPort'
    } elseif ($Name -in 'ConnectServer','ChatServer') { $key+='TCP' }
    $path=Join-Path $srv "$Name\$exe"
    $procs=@(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($exe)) -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq $path })
    $item=[ordered]@{nome=$Name;instancias=$procs.Count;tcp=$null;udp=$null;pronto=$false;conexoes=$null}
    $item.tcp=Get-HardPort $config $key
    if ($Name -eq 'ConnectServer') { $item.udp=Get-HardPort $config 'ConnectServerPortUDP' }
    if ($procs.Count -eq 0) { return $item }
    if ($procs.Count -ne 1) { $alerts.Add("Processos duplicados em $Name."); return $item }
    $p=$procs[0]
    $item['pid']=$p.Id
    if ($p.MainWindowTitle -match '(?:QSize|QueueSize)\s*:\s*(\d+)'){$item['fila']=[int]$Matches[1]}
    $item['ramMiB']=[Math]::Round($p.WorkingSet64/1MB,1)
    if ($p.MainWindowTitle -match 'PlayerCount\s*:\s*(\d+)/(\d+).*OffAttack\s*:\s*(\d+).*OffStore\s*:\s*(\d+)') {
        $item['jogadores']=[int]$Matches[1]
        $item['limiteJogadores']=[int]$Matches[2]
        $item['ataquesOffline']=[int]$Matches[3]
        $item['lojasOffline']=[int]$Matches[4]
    }
    if ($p.MainWindowTitle -match 'MonsterCount\s*:\s*(\d+)/(\d+)') {
        $item['monstros']=[int]$Matches[1]
        $item['limiteMonstros']=[int]$Matches[2]
        if ($item.limiteMonstros -gt 0 -and ($item.monstros*100/$item.limiteMonstros) -ge $AlertaMonstros) {
            $alerts.Add("Ocupação de monstros em $Name atingiu $AlertaMonstros% ou mais.")
        }
    }
    if ($netOK) {
        $item.conexoes=@($established | Where-Object OwningProcess -eq $p.Id).Count
        $tcp=@($listeners | Where-Object { $_.LocalPort -eq $item.tcp -and $_.LocalAddress -in '0.0.0.0','127.0.0.1' } |
            Select-Object -ExpandProperty OwningProcess -Unique)
        $item.pronto=($tcp.Count -eq 1 -and $tcp[0] -eq $p.Id)
        if ($item.udp) {
            $udp=@($endpoints | Where-Object { $_.LocalPort -eq $item.udp -and $_.LocalAddress -in '0.0.0.0','127.0.0.1' } |
                Select-Object -ExpandProperty OwningProcess -Unique)
            $item.pronto=($item.pronto -and $udp.Count -eq 1 -and $udp[0] -eq $p.Id)
        }
    }
    return $item
}

function Get-HardDatabase {
    $sql=[ordered]@{servico='Desconhecido';MuOnline=$null;BattleCore=$null;contasConectadas=$null}
    try {
        $sql.servico=(Get-Service -Name MSSQLSERVER).Status.ToString()
        if ($sql.servico -ne 'Running') { $alerts.Add('MSSQLSERVER está parado.'); return $sql }
        $cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=master;Integrated Security=SSPI;Connect Timeout=4;Pooling=False;Application Name=Monitor local B9')
        try {
            $cn.Open()
            $query=$cn.CreateCommand()
            $query.CommandTimeout=5
            $query.CommandText="SELECT name,state_desc FROM sys.databases WHERE name IN ('MuOnline','BattleCore')"
            $reader=$query.ExecuteReader()
            try { while($reader.Read()){ $sql[$reader.GetString(0)]=$reader.GetString(1) } } finally { $reader.Dispose() }
            if ($sql.MuOnline -eq 'ONLINE') {
                $query.CommandText='SELECT COUNT_BIG(*) FROM MuOnline.dbo.MEMB_STAT WHERE ConnectStat=1'
                $sql.contasConectadas=[long]$query.ExecuteScalar()
            }
            if ($sql.MuOnline -ne 'ONLINE' -or $sql.BattleCore -ne 'ONLINE') { $alerts.Add('Verifique os dois bancos do jogo.') }
        } finally { $cn.Dispose() }
    } catch { $alerts.Add('Falha na consulta local do SQL Server. Verifique a instância e o acesso do Windows.') }
    return $sql
}

function Test-HardDaily([string]$Day) {
    if (!(Test-Path -LiteralPath $backupRoot)) { return $false }
    foreach ($dir in Get-ChildItem -LiteralPath $backupRoot -Directory -Filter "$Day-*") {
        if (Test-Path -LiteralPath (Join-Path $dir.FullName 'confirmado.json') -PathType Leaf) { return $true }
    }
    return $false
}

function Add-HardLine([string]$Name,$Entry) {
    $path=Join-Path $folder $Name
    if ((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'O destino do log é um link. Revise o diretório.'
    }
    $json=ConvertTo-Json -InputObject $Entry -Depth 6 -Compress
    [IO.File]::AppendAllText($path,$json+[Environment]::NewLine,$utf8)
}

[void][IO.Directory]::CreateDirectory($folder)
if ((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Monitoramento deve ser uma pasta local.' }
$mutex=[Threading.Mutex]::new($false,'Local\MUDevsHardMonitor20_2_3')
$acquired=$false
try {
    try { $acquired=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired=$true }
    if (!$acquired) { throw 'O monitor já está ativo nesta sessão do Windows.' }
    $ciclo=0
    $retryAt=[datetime]::MinValue
    $nextSync=[datetime]::MinValue
    $lastSync=$null
    $syncStatus=$null
    $nextZen=[datetime]::MinValue
    $lastZen=$null
    $zenStatus=$null
    do {
        $ciclo++
        $alerts=[Collections.Generic.List[string]]::new()
        $stamp=[DateTimeOffset]::Now
        $day=$stamp.ToString('yyyyMMdd')
        $report=[ordered]@{
            instante=$stamp.ToString('o');modo=$(if($UmaVez){'leitura'}else{'continuo'})
            cpuPct=$null;ramPct=$null;ramLivreMiB=$null;discoLivreGiB=$null
            sql=Get-HardDatabase
            portal='fechado';backup='pendente'
        }
        try {
            try {
                $sample=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -OperationTimeoutSec 5 -ErrorAction Stop
                if ($null -eq $sample -or $null -eq $sample.PercentProcessorTime) {throw 'Sem amostra do contador'}
                $report.cpuPct=[int]$sample.PercentProcessorTime
            } catch {
                $readings=@(Get-CimInstance -ClassName Win32_Processor -OperationTimeoutSec 5 -ErrorAction Stop |
                    Where-Object {$null -ne $_.LoadPercentage -and $_.LoadPercentage -ge 0 -and $_.LoadPercentage -le 100})
                if(!$readings.Count){throw 'Sem leitura alternativa'}
                $report.cpuPct=[int]($readings | Measure-Object -Property LoadPercentage -Average).Average
            }
            if ($report.cpuPct -ge $AlertaCpu) { $alerts.Add("CPU em $($report.cpuPct)%.") }
        } catch { $alerts.Add('Não foi possível medir a CPU.') }
        try {
            $os=Get-CimInstance -ClassName Win32_OperatingSystem -OperationTimeoutSec 5
            $report.ramPct=[Math]::Round(100*(1-$os.FreePhysicalMemory/$os.TotalVisibleMemorySize),1)
            $report.ramLivreMiB=[int]($os.FreePhysicalMemory/1024)
            if ($report.ramPct -ge $AlertaRam) { $alerts.Add("RAM em $($report.ramPct)%.") }
        } catch { $alerts.Add('Não foi possível medir a memória.') }
        try {
            $disk=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($root))
            $report.discoLivreGiB=[Math]::Round($disk.AvailableFreeSpace/1GB,2)
            if ($report.discoLivreGiB -lt $MinimoLivreGB) { $alerts.Add("Menos de $MinimoLivreGB GiB livres na unidade do projeto.") }
        } catch { $alerts.Add('Não foi possível medir o espaço em disco.') }
        $netOK=$false
        try {
            $sockets=@(Get-NetTCPConnection)
            $listeners=@($sockets | Where-Object State -eq 'Listen')
            $established=@($sockets | Where-Object State -eq 'Established')
            $endpoints=@(Get-NetUDPEndpoint)
            $netOK=$true
            $portal=@(Get-Process -Name PortalHard -ErrorAction SilentlyContinue | Where-Object Path -eq (Join-Path $root 'PortalLocal\PortalHard.exe'))
            if ($portal.Count -gt 0) {
                $web=@($listeners | Where-Object { $_.OwningProcess -in $portal.Id })
                if ($portal.Count -eq 1 -and $web.Count -eq 1 -and $web[0].LocalAddress -eq '127.0.0.1') {
                    $report.portal='local'
                } else { $report.portal='revisar'; $alerts.Add('Confira o processo e o endereço de escuta do portal.') }
            }
        } catch { $alerts.Add('Não foi possível conferir todos os processos e portas.'); $report.portal='indeterminado' }
        $report['processos']=@(foreach ($name in $components) {
            try { Get-HardComponent $name }
            catch { $alerts.Add("Falha ao ler processo ou configuração de $name."); [ordered]@{nome=$name;pronto=$false} }
        })
        $unready=@($report.processos | Where-Object { !$_.pronto } | ForEach-Object { $_.nome })
        $ready=$components.Count-$unready.Count
        if ($unready.Count) { $alerts.Add("Processos ou portas sem confirmação em $($unready -join ', ').") }

        try {
            if ($SemBackup) {
                $report.backup='desativado para esta sessão'
            } elseif (Test-HardDaily $day) {
                $report.backup='confirmado'
            } elseif ($UmaVez) {
                $report.backup='sem confirmação hoje'
            } elseif ($null -eq $report.discoLivreGiB -or $report.discoLivreGiB -lt $MinimoLivreGB) {
                $report.backup='adiado por espaço em disco'
            } elseif ($report.sql.MuOnline -ne 'ONLINE' -or $report.sql.BattleCore -ne 'ONLINE') {
                $report.backup='aguarda os bancos'
            } elseif ([datetime]::UtcNow -ge $retryAt) {
                $retryAt=[datetime]::UtcNow.AddHours(1)
                $null=& (Join-Path $PSScriptRoot 'Backup-Hard.ps1') -SeNecessario -RetencaoDias $RetencaoDias
                if (!(Test-HardDaily (Get-Date -Format yyyyMMdd))) { throw 'Backup sem confirmação.' }
                $report.backup='confirmado'
                $retryAt=[datetime]::MinValue
            } else { $report.backup='aguarda nova tentativa' }
        } catch { $report.backup='falha'; $retryAt=[datetime]::UtcNow.AddHours(1) }
        if (!$SemBackup -and $report.backup -ne 'confirmado') { $alerts.Add("Backup diário $($report.backup).") }
        if(!$UmaVez -and !$SemSincronizacao){
            if($null -eq $report.discoLivreGiB -or $report.discoLivreGiB -lt $MinimoLivreGB){
                $report['catalogos']='adiado por espaço em disco'
            }else{
                if([datetime]::UtcNow -ge $nextSync){
                    try{
                        $syncStatus=& (Join-Path $PSScriptRoot 'Sincronizar-Hard.ps1')
                        $nextSync=[datetime]::UtcNow.AddMinutes($IntervaloCatalogosMinutos)
                        $lastSync=[DateTimeOffset]::Now.ToString('o')
                    }catch{
                        $syncStatus='falha'
                        $nextSync=[datetime]::UtcNow.AddHours(1)
                    }
                }
                $report['catalogos']=$syncStatus
                $report['ultimaSincronizacao']=$lastSync
                if($syncStatus -eq 'falha'){
                    $alerts.Add('Revise os catálogos em Scripts\Sincronizar-Hard.ps1. Nova tentativa automática em até uma hora.')
                }
            }
        }
        if(!$UmaVez -and !$SemColetaZen){
            if($report.sql.MuOnline -ne 'ONLINE'){
                $report['coletaZen']='aguarda o MuOnline'
            }elseif($null -eq $report.discoLivreGiB -or $report.discoLivreGiB -lt $MinimoLivreGB){
                $report['coletaZen']='adiada por espaço em disco'
            }else{
                if([datetime]::UtcNow -ge $nextZen){
                    try{
                        $zen=& (Join-Path $PSScriptRoot 'Medir-Zen.ps1') -AlertaVariacaoZen $AlertaVariacaoZen
                        $lastZen=$zen.utc
                        $zenStatus='gravada'
                        if($zen.alerta){
                            $alerts.Add("Variação absoluta do saldo total desde a última amostra atingiu $AlertaVariacaoZen Zen ou mais.")
                        }
                    }catch{
                        $zenStatus='falha'
                        $alerts.Add('Amostra de Zen indisponível. Confira Scripts\Medir-Zen.ps1 e a pasta Monitoramento\Economia.')
                    }
                    $nextZen=[datetime]::UtcNow.AddMinutes($IntervaloZenMinutos)
                }
                $report['coletaZen']=$zenStatus
            }
            $report['ultimaColetaZenUtc']=$lastZen
        }
        $report['alertas']=$alerts.ToArray()
        Add-HardLine "$day.jsonl" $report
        Write-Host ("{0} | MU {1}/7 | SQL {2} e {3} | CPU {4}% | RAM {5}% | {6} GiB livres | Backup {7}" -f $stamp.ToString('HH:mm:ss'),$ready,$report.sql.MuOnline,$report.sql.BattleCore,$report.cpuPct,$report.ramPct,$report.discoLivreGiB,$report.backup)
        if ($alerts.Count) {
            Add-HardLine "$day-alertas.jsonl" ([ordered]@{instante=$report.instante;alertas=$report.alertas})
            foreach ($message in $alerts) { Write-Warning $message }
        }
        if (!$UmaVez) {
            # Uma amostra por segundo, sem ler a memória ou o tráfego de rede.
            $normal=@($report.processos | Where-Object {$_.nome -eq 'GameServer' -and $_.pronto})
            if($normal.Count -ne 1){Start-Sleep -Seconds $IntervaloSegundos;continue}
            $amostras=0;$pico=0;$soma=0L;$ocupadas=0;$picoEm=$null;$comCliente=0
            $inicio=[DateTimeOffset]::Now
            $cliente=Join-Path $root 'Client S20.2-3\[MUDevs Emulator] Base Client S20.2-3\main.exe'
            $duracao=[Diagnostics.Stopwatch]::StartNew()
            while($duracao.Elapsed.TotalSeconds -lt $IntervaloSegundos){
                $mundo=Get-Process -Id $normal[0].pid -ErrorAction SilentlyContinue
                if(!$mundo -or $mundo.Path -ne "$srv\GameServer\GameServer.exe"){break}
                if($mundo.MainWindowTitle -match 'QSize\s*:\s*(\d+)'){
                    $fila=[int]$Matches[1]
                    if(!$amostras -or $fila -gt $pico){$pico=$fila;$picoEm=[DateTimeOffset]::Now.ToString('o')}
                    if($fila -gt 0){$ocupadas++}
                    if(Get-Process -Name main -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $cliente}){$comCliente++}
                    $soma+=$fila;$amostras++
                }
                Start-Sleep -Milliseconds 1000
            }
            if($amostras){
                $fim=[DateTimeOffset]::Now
                $linhaFila=[ordered]@{inicio=$inicio.ToString('o');fim=$fim.ToString('o');amostras=$amostras;cliente=$comCliente;comFila=$ocupadas;media=[math]::Round($soma/$amostras,2);pico=$pico;picoEm=$picoEm}
                Add-HardLine ($fim.ToString('yyyyMMdd')+'-fila.jsonl') $linhaFila
                Write-Host ("Fila do mundo | pico {0} | com fila {1}/{2} | cliente detectado {3}/{2}" -f $pico,$ocupadas,$amostras,$comCliente)
            }else{Start-Sleep -Seconds 1}
        }
    } until ($UmaVez -or ($Ciclos -gt 0 -and $ciclo -ge $Ciclos))
} finally {
    if ($acquired) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
