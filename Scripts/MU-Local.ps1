#requires -Version 5.1
<#
    Sem argumentos, apenas diagnostico. Requer isolamento ou bloqueios verificados.
    -Acao Iniciar  abre os sete processos e espera por cada porta.
    -Acao Cliente  valida o destino conhecido e os processos prontos.
    -Acao Jogar    com o Manager aberto, usa apenas o servidor existente.
    -Acao ConferirParada verifica a atividade sem encerrar processos.
    -Acao Desligar solicita o fechamento pela janela de cada processo.
    Nao eleva privilegios nem altera firewall, rede, servicos ou arquivos do pacote.
#>
[CmdletBinding()]
param(
    [ValidateSet('Diagnostico','Iniciar','Cliente','Desligar','ConferirParada','Jogar')]
    [string] $Acao = 'Diagnostico',
    [switch] $MainLocalConfirmado
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$srv = Join-Path $root 'Server season 20.2-3'
$cli = Join-Path $root 'Client S20.2-3\[MUDevs Emulator] Base Client S20.2-3'
$configPath = Join-Path $env:APPDATA 'server-manager\processes.json'
$managerExe = Join-Path $srv 'Server Manager - StartUp.exe'
function Test-MuManager {
    return [bool]((Find-MuProcess $managerExe) -or (Get-Process -Name 'Server Manager Modern','server-manager' -ErrorAction SilentlyContinue))
}
function Read-MuSetting([string]$Path,[string]$Key) {
    $lines = @(Get-Content -LiteralPath (Join-Path $srv $Path) | Where-Object { $_ -match "^\s*$([regex]::Escape($Key))\s*=" })
    if ($lines.Count -ne 1) { throw "Configuracao ausente ou duplicada em $Path ($Key)." }
    $lines[0].Split('=',2)[1].Trim()
}
function Find-MuProcess([string]$File) {
    $name = [IO.Path]::GetFileNameWithoutExtension($File)
    Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $File }
}
function Confirm-MuFile([string]$File) {
    $record = @($bins | Where-Object { (Join-Path $root $_.CaminhoRelativo) -eq $File })
    if ($record.Count -ne 1 -or $record[0].Authenticode -ne 'Valid' -or
        (Get-FileHash -LiteralPath $File).Hash -ne $record[0].SHA256) {
        throw "O executavel precisa de nova verificacao de procedencia e integridade. $File"
    }
}
function Get-MuInterfaces {
    [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() | Where-Object {
        $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' -and
        @($_.GetIPProperties().UnicastAddresses | Where-Object { -not [Net.IPAddress]::IsLoopback($_.Address) }).Count -gt 0
    }
}
function Assert-MuIsolation {
    $active = @(Get-MuInterfaces)
    if (-not $active.Count) { return }
    # Leitura apenas. Com rede ativa, exigir bloqueio de entrada efetivo em
    # todos os perfis e regra de bloqueio especifica por executavel.
    $services = @(Get-Service -Name BFE,mpssvc)
    if ($services.Count -ne 2 -or ($services | Where-Object Status -ne 'Running')) { throw 'Firewall indisponivel.' }
    $fw = New-Object -ComObject HNetCfg.FwPolicy2
    try {
        foreach ($profileId in 1,2,4) {
            if (-not $fw.FirewallEnabled($profileId) -or $fw.DefaultInboundAction($profileId) -ne 0) {
                throw "Sem bloqueio padrao de entrada no perfil $profileId."
            }
            if (@($fw.ExcludedInterfaces($profileId) | Where-Object { $_ }).Count) {
                throw "Interfaces excluidas da protecao do firewall no perfil $profileId."
            }
        }
        $blocked = @($fw.Rules | Where-Object {
            $_.Grouping -eq 'MUDevs local 20.2-3' -and $_.Enabled -and
            $_.Direction -eq 1 -and $_.Action -eq 0 -and $_.Protocol -eq 256 -and
            ($_.Profiles -band 7) -eq 7 -and $_.InterfaceTypes -eq 'All' -and
            $_.LocalAddresses -eq '*' -and -not $_.ServiceName -and -not $_.LocalAppPackageId -and
            $_.RemoteAddresses -eq '0.0.0.0-126.255.255.255,128.0.0.0-255.255.255.255,::2-ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff'
        })
        foreach ($target in $apps) {
            if (-not ($blocked | Where-Object { $_.ApplicationName -eq $target.Path })) {
                throw "Falta bloqueio externo de entrada verificado para $($target.Name). Nao autorize acesso de rede."
            }
        }
    } finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($fw) }
}
function Get-MuSockets {
    $listeners = @(Get-NetTCPConnection -ErrorAction Stop | Where-Object State -eq 'Listen')
    foreach ($socket in $listeners) {
        [pscustomobject]@{Type='TCP';Port=$socket.LocalPort;IP=$socket.LocalAddress;Owner=$socket.OwningProcess}
    }
    foreach ($socket in Get-NetUDPEndpoint) {
        [pscustomobject]@{Type='UDP';Port=$socket.LocalPort;IP=$socket.LocalAddress;Owner=$socket.OwningProcess}
    }
}
function Test-MuReady($App,$Sockets) {
    $running = @(Find-MuProcess $App.Path)
    if (-not $running.Count) { return $false }
    $listenerId = $null
    foreach ($endpoint in $App.Endpoints) {
        $owners = @($Sockets | Where-Object {
            "$($_.Type)/$($_.Port)" -eq $endpoint -and $_.IP -in '127.0.0.1','0.0.0.0'
        } | Select-Object -ExpandProperty Owner -Unique)
        if ($owners.Count -ne 1 -or $owners[0] -notin $running.Id) { return $false }
        if ($null -ne $listenerId -and $listenerId -ne $owners[0]) { return $false }
        $listenerId = $owners[0]
    }
    if ($null -eq $listenerId) { return $false }
    if ($App.Name -in 'GameServer','GameServerCS') {
        # A porta abre antes do carregamento do mapa e da sincronizacao com o castelo.
        if ($running.Count -ne 1 -or $running[0].MainWindowTitle -notmatch 'MonsterCount\s*:\s*[1-9]\d*/\d+') { return $false }
        $connections = @(Get-NetTCPConnection -State Established -OwningProcess $listenerId -ErrorAction SilentlyContinue |
            Where-Object { $_.LocalAddress -eq '127.0.0.1' -and $_.RemoteAddress -eq '127.0.0.1' } |
            Select-Object -ExpandProperty RemotePort)
        foreach ($peer in 'JoinServer','DataServer','EXDataServer') {
            $port = [int](Read-MuSetting "$peer\$peer.ini" ($peer+'Port'))
            if ($port -notin $connections) { return $false }
        }
    }
    return $true
}
$apps = @(foreach ($sub in 'DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS') {
    $file = "$sub.exe"
    $ini = "$sub\$sub.ini"
    if ($sub -in 'GameServer','GameServerCS') {
        $file = 'GameServer.exe'
        $ini = "$sub\DATA\GameServerInfo - Common.dat"
        $key = 'ServerPort'
    } elseif ($sub -in 'ChatServer','ConnectServer') { $key = $sub+'PortTCP' }
    else { $key = $sub+'Port' }
    $ports = @()
    if ($Acao -ne 'Desligar') {
        $ports = @("TCP/$([int](Read-MuSetting $ini $key))")
        if ($sub -eq 'ConnectServer') { $ports += "UDP/$([int](Read-MuSetting $ini 'ConnectServerPortUDP'))" }
    }
    [pscustomobject]@{Name=$sub;Path=(Join-Path $srv "$sub\$file");Endpoints=$ports}
})
$clientExe = Join-Path $cli '1 - StartGame.exe'
$mainExe = Join-Path $cli 'main.exe'
$clientActive = @(Find-MuProcess $mainExe) + @(Find-MuProcess $clientExe)
function Assert-MuSemAtividade {
    if ((Test-MuManager) -or (Find-MuProcess $clientExe) -or (Find-MuProcess $mainExe)) {
        throw 'Feche o cliente, o launcher e o gerenciador antes de desligar.'
    }
    $mundos=@(Get-Process -Name GameServer,GameServerCS -ErrorAction SilentlyContinue)
    if (!$mundos.Count) { return }
    foreach ($mundo in $mundos) {
        if (!$mundo.Path) { throw 'Nao foi possivel identificar um mundo. Confira a janela.' }
        if ($mundo.Path -notin "$srv\GameServer\GameServer.exe","$srv\GameServerCS\GameServer.exe") { continue }
        $titulo=$mundo.MainWindowTitle
        if (!$mundo.Responding -or $titulo -notmatch 'PlayerCount\s*:\s*0/' -or
            $titulo -notmatch 'OffAttack:\s*0\s*-\s*OffStore:\s*0\)') {
            throw 'Mundo ocupado ou em transicao. Verifique jogadores, lojas e ataques offline.'
        }
    }
    $cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Pooling=False;Connect Timeout=5')
    try {
        $cn.Open()
        $q=$cn.CreateCommand()
        $q.CommandTimeout=5
        $q.CommandText='SELECT (SELECT COUNT_BIG(*) FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)
            +(SELECT COUNT_BIG(*) FROM dbo.RestoreOffline)
            +(SELECT COUNT_BIG(*) FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)'
        if ([long]$q.ExecuteScalar() -ne 0) { throw 'O SQL indica atividade de jogadores ou lojas. Parada suspensa.' }
    } finally { $cn.Dispose() }
}
if ($Acao -in 'Desligar','ConferirParada') {
    if ($clientActive.Count) { throw 'Saia do jogo e do launcher primeiro.' }
    if (Test-MuManager) {
        throw 'Manager aberto. Desative o reinicio automatico e feche os processos pelas janelas, na ordem inversa. Nao use a parada forcada.'
    }
    Assert-MuSemAtividade
    if ($Acao -eq 'ConferirParada') {
        Write-Host 'Sem atividade detectada. Esta verificacao nao encerra processos.'
        return
    }
    [array]::Reverse($apps)
    foreach ($app in $apps) {
        foreach ($proc in @(Find-MuProcess $app.Path)) {
            Assert-MuSemAtividade
            Write-Host "Solicitando saida de $($app.Name). Confirme na janela e aguarde o salvamento."
            if (-not $proc.CloseMainWindow() -or -not $proc.WaitForExit(120000)) {
                throw "Feche $($app.Name) manualmente antes de prosseguir. Nenhum processo foi forcado."
            }
        }
    }
    foreach ($app in $apps) {
        if (Find-MuProcess $app.Path) { throw "Ainda em execucao: $($app.Name). Verifique o reinicio automatico." }
    }
    Write-Host 'Nenhum processo MU deste pacote ficou pendente na sequencia. SQL preservado.'
    return
}
$bins = Import-Csv -LiteralPath (Join-Path $root 'Inventario\Binarios.csv') -Delimiter ';' -Encoding UTF8
$checks = [Collections.Generic.List[string]]::new()
try {
    $profileData = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if (@($profileData).Count -ne $apps.Count) { throw 'Quantidade de processos do Manager divergente.' }
    for ($n=0; $n -lt $apps.Count; $n++) {
        $a = $apps[$n]
        if ($profileData[$n].path -ne $a.Path -or $profileData[$n].args -ne '' -or
            $profileData[$n].name -ne "$($a.Name).exe" -or -not $profileData[$n].run) {
            throw "Perfil do Manager divergente em $($a.Name)."
        }
        Confirm-MuFile $a.Path
    }
    Write-Host 'Manager e sete executaveis conferidos com o inventario.'
} catch { $checks.Add($_.Exception.Message) }
try {
    $list = Get-Content -LiteralPath (Join-Path $srv 'ConnectServer\ServerList.dat')
    $map = Get-Content -LiteralPath (Join-Path $srv 'Data\MapServerInfo.dat')
    $chatIP = Read-MuSetting 'EXDataServer\EXDataServer.ini' 'ChatServerAddress'
    if (-not (Get-NetIPAddress -AddressFamily IPv4 -AddressState Preferred -IPAddress '192.168.0.6' -ErrorAction SilentlyContinue)) {
        throw 'O IP anunciado aos jogadores nao pertence mais a este PC. Revise mu.devs, ServerList.dat, MapServerInfo.dat e EXDataServer.ini.'
    }
    if ($chatIP -ne '192.168.0.6') { throw 'ChatServerAddress difere do endereco local.' }
    foreach ($link in @(
        'JoinServer,ConnectServerAddress','ConnectServer,JoinServerAddress',
        'ChatServer,ChatServerAddress','ChatServer,JoinServerAddress','ChatServer,DataServerAddress'
    )) {
        $component,$field = $link.Split(',')
        if ((Read-MuSetting "$component\$component.ini" $field) -ne '127.0.0.1') {
            throw "Endereco diferente de loopback em $component ($field)."
        }
    }
    foreach ($link in @(
        'JoinServer,ConnectServerPort,ConnectServer,ConnectServerPortUDP',
        'JoinServer,ConnectServerPortUDP,ConnectServer,ConnectServerPortUDP',
        'ConnectServer,JoinServerPort,JoinServer,JoinServerPort',
        'ChatServer,JoinServerPort,JoinServer,JoinServerPort',
        'ChatServer,DataserverPort,EXDataServer,EXDataServerPort'
    )) {
        $component,$field,$peer,$peerField = $link.Split(',')
        if ((Read-MuSetting "$component\$component.ini" $field) -ne (Read-MuSetting "$peer\$peer.ini" $peerField)) {
            throw "Porta divergente entre $component e $peer ($field)."
        }
    }
    $links = @{DataServer='DataServerPort';EXDataServer='EXDataServerPort';JoinServer='JoinServerPort';ConnectServer='ConnectServerPortUDP'}
    foreach ($name in 'GameServer','GameServerCS') {
        $ini = "$name\DATA\GameServerInfo - Common.dat"
        $code = [int](Read-MuSetting $ini 'ServerCode')
        $port = [int](Read-MuSetting $ini 'ServerPort')
        if (-not ($list -match "^\s*$code\s+\d+\s+""$name""\s+""192\.168\.0\.6""\s+$port\s") -or
            -not ($map -match "^\s*$code\s+\d+\s+\d+\s+S192\.168\.0\.6\s+$port\s")) { throw "Mapa ou lista divergente em $name." }
        foreach ($dep in $links.Keys) {
            if ((Read-MuSetting $ini ($dep+'Address')) -ne '127.0.0.1' -or
                (Read-MuSetting $ini ($dep+'Port')) -ne (Read-MuSetting "$dep\$dep.ini" $links[$dep])) {
                throw "Destino de $dep divergente em $name."
            }
        }
        if ((Read-MuSetting $ini 'CloseGameServerSaveData') -ne '1') { throw "Revisar salvamento de $name." }
    }
    foreach ($field in 'ServerSerial','ServerVersion') {
        if ((Read-MuSetting 'GameServer\DATA\GameServerInfo - Common.dat' $field) -cne
            (Read-MuSetting 'GameServerCS\DATA\GameServerInfo - Common.dat' $field)) { throw "Divergencia em $field." }
    }
    Write-Host 'Enderecos locais, portas dos GS, versao e serial entre os GS conferidos.'
} catch { $checks.Add($_.Exception.Message) }
try { & (Join-Path $PSScriptRoot 'Configurar-ODBC.ps1') } catch { $checks.Add($_.Exception.Message) }
$sockets = @(Get-MuSockets)
$ports = @($apps | ForEach-Object { $_.Endpoints } | ForEach-Object { [int]$_.Split('/')[1] })
$ref = [int](Read-MuSetting 'ChatServer\ChatServer.ini' 'ChatServerPort')
$editorPort = [int](Read-MuSetting 'Mu Editor\MuEditor.ini' 'PORT')
$ports += $ref,$editorPort
$open = @($sockets | Where-Object { $_.Port -in $ports })
foreach ($app in $apps) {
    if (@(Find-MuProcess $app.Path).Count -gt 1) {
        Write-Warning "Copias duplicadas de $($app.Name). Confira os PIDs com portas. Nao clique em Iniciar Todos novamente."
    }
    $state = if (Test-MuReady $app $sockets) {'Processo e portas detectados'} elseif (Find-MuProcess $app.Path) {'Aguardando portas ou carga do mundo'} else {'Parado'}
    Write-Host ("{0,-15} {1,-20} {2}" -f $app.Name,($app.Endpoints -join ' '),$state)
}
Write-Host "Referencias adicionais verificadas: ChatServerPort $ref e porta do editor $editorPort."
if ($open.Count) {
    $open | Sort-Object Port | Format-Table Type,IP,Port,Owner -AutoSize | Out-Host
    if ($open | Where-Object { -not [Net.IPAddress]::IsLoopback([Net.IPAddress]::Parse($_.IP)) }) {
        Write-Warning 'Ha escutas fora do loopback. Mantenha o ambiente isolado e confira os PIDs.'
    }
} else { Write-Host 'Nenhuma das portas verificadas esta em escuta TCP ou ocupada em UDP.' }
$active = @(Get-MuInterfaces)
if ($active.Count) {
    try {
        Assert-MuIsolation
        Write-Host 'Firewall ativo com sete bloqueios de entrada externa verificados. Nao autorize novas excecoes.'
    } catch { $checks.Add($_.Exception.Message) }
}
Write-Host "Cliente ou launcher em execucao: $($clientActive.Count -gt 0)."
foreach ($proc in $clientActive) {
    Get-NetTCPConnection -OwningProcess $proc.Id -ErrorAction SilentlyContinue |
        Select-Object OwningProcess,State,RemoteAddress,RemotePort | Format-Table | Out-Host
}
$logs = @(Get-ChildItem -LiteralPath $srv,$cli -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 10)
Write-Host "Logs .log recentes (ate 10): $($logs.Count)."
foreach ($log in $logs) {
    if ($log.Name -in 'Error.log','MuError.log' -and $log.FullName.StartsWith($cli + '\',[StringComparison]::OrdinalIgnoreCase)) {
        Write-Host "$($log.Name) do cliente em formato binario. Ultima gravacao: $($log.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))."
        continue
    }
    $errors = @(Get-Content -LiteralPath $log.FullName -Tail 150 | Select-String -Pattern '\berro(r)?\b|failed|exception|cannot|falha|unable')
    Write-Host "$($log.FullName.Substring($root.Length + 1)) - indicios nas ultimas 150 linhas: $($errors.Count)"
}
foreach ($msg in $checks) { Write-Warning $msg }
if ($Acao -eq 'Diagnostico') {
    if ($checks.Count) { Write-Warning 'Ha pre-requisitos pendentes.'; exit 1 }
    return
}
if ($checks.Count) { throw 'Pre-requisitos pendentes. Partida cancelada.' }
Assert-MuIsolation
# A fila da Central vive no portal de loopback. Reutilize a instância existente.
if ($Acao -in 'Jogar','Iniciar') {
    [void][IO.Directory]::CreateDirectory((Join-Path $root 'Hard\Dados\PontosMaster'))
    $central = Join-Path $root 'Hard\Dados\central-local.txt'
    if ([IO.File]::Exists($central) -and [IO.File]::ReadAllText($central).Trim() -ceq 'MU-B9-CENTRAL-V1-LOCAL') {
        $endereco = & (Join-Path $PSScriptRoot 'Portal-Hard.ps1') -SemNavegador
        Write-Host "Central Hard local em $endereco"
    }
}
if ($clientActive.Count) { Write-Host 'Cliente ja aberto. Use a janela existente.'; return }
if ($Acao -eq 'Cliente' -or ($Acao -eq 'Jogar' -and (Test-MuManager))) {
    Write-Host 'Usando o servidor existente. Nenhum processo de servidor sera iniciado.'
    $mainData = Join-Path $cli 'mu.devs'
    if (-not (Test-Path -LiteralPath $mainData -PathType Leaf)) { throw 'mu.devs ausente na pasta do cliente.' }
    $profileHash = (Get-FileHash -LiteralPath $mainData).Hash
    if ($profileHash -eq '66C798F769A86EEFDE273AE9E6CBC595E565DD45A1C3A722B78E3FEDEEB795A4') {
        if (-not (Get-NetIPAddress -AddressFamily IPv4 -AddressState Preferred -IPAddress '192.168.0.6' -ErrorAction SilentlyContinue)) {
            throw 'O IPv4 do mu.devs nao pertence mais a este PC. Reveja o IP local no gerador antes de jogar.'
        }
    } elseif (-not $MainLocalConfirmado -and $profileHash -ne '8FCF564B29845CAE5D9A857498315315F7BFE2A0FFAA4820FD356873885B1BC7') {
        throw 'O mu.devs mudou. Confirme o destino local do arquivo oficial antes de usar -MainLocalConfirmado.'
    }
    $sockets = @(Get-MuSockets)
    foreach ($app in $apps) { if (-not (Test-MuReady $app $sockets)) { throw "$($app.Name) ainda nao esta pronto em $($app.Endpoints). Verifique o Manager e aguarde a inicializacao antes de abrir o cliente." } }
    Confirm-MuFile $clientExe
    $clientSignature = Get-AuthenticodeSignature -LiteralPath $mainExe
    $dllSignature = Get-AuthenticodeSignature -LiteralPath (Join-Path $cli 'Main.dll')
    if ($clientSignature.Status -ne 'Valid' -or $dllSignature.Status -ne 'Valid') { throw 'Revise as assinaturas do cliente antes de executar.' }
    Assert-MuIsolation
    $launcher = [Diagnostics.ProcessStartInfo]::new()
    $launcher.FileName = $clientExe
    $launcher.WorkingDirectory = $cli
    $launcher.UseShellExecute = $true
    try {
        [void][Diagnostics.Process]::Start($launcher)
    } catch {
        $reason = $_.Exception.GetBaseException()
        if ($reason -is [ComponentModel.Win32Exception] -and $reason.NativeErrorCode -eq 1223) {
            Write-Warning 'O Windows cancelou a abertura de 1 - StartGame.exe. O servidor continua ligado. Para tentar de novo, use Jogar MU.cmd, sem clicar em Iniciar Todos.'
            exit 1
        }
        throw
    }
    return
}
if (Test-MuManager) { throw 'Manager aberto. Nao misture os dois metodos de partida.' }
foreach ($app in $apps) {
    $prior = @(Find-MuProcess $app.Path)
    if ($prior.Count -gt 1) { throw "Mais de uma instancia de $($app.Name). Confira as janelas." }
    $owner = if ($prior.Count) { $prior[0].Id } else { -1 }
    if ($open | Where-Object { "$($_.Type)/$($_.Port)" -in $app.Endpoints -and $_.Owner -ne $owner }) { throw "Porta ocupada em $($app.Name)." }
}
function Start-MuApp($app) {
    Assert-MuIsolation
    $prior = @(Find-MuProcess $app.Path)
    if ($prior.Count -eq 1) {
        Write-Host "Usando $($app.Name) ja aberto, PID $($prior[0].Id)."
        return $prior[0]
    }
    if ($prior.Count -gt 1) { throw "Mais de uma instancia de $($app.Name)." }
    Write-Host "Iniciando $($app.Name)..."
    Start-Process -FilePath $app.Path -WorkingDirectory (Split-Path -LiteralPath $app.Path) -PassThru
}
# Os tres primeiros processos dependem do banco e podem abrir as conexoes em paralelo.
$started = @{}
foreach ($app in $apps[0..2]) { $started[$app.Name] = Start-MuApp $app }
foreach ($app in $apps) {
    if (-not $started.ContainsKey($app.Name)) { $started[$app.Name] = Start-MuApp $app }
    $proc = $started[$app.Name]
    $limit = [DateTime]::UtcNow.AddMinutes(20)
    $nextMessage = [DateTime]::UtcNow.AddSeconds(30)
    do {
        Assert-MuIsolation
        if ($proc.HasExited) { throw "Saida inesperada de $($app.Name). Revise a janela e os logs." }
        if ($app.Name -in 'GameServer','GameServerCS') {
            $proc.Refresh()
            if ($proc.MainWindowTitle -match '^(Erro|Error)$') {
                if ($app.Name -eq 'GameServerCS') {
                    Write-Warning 'Se o log parou em CastleSiege Init, consulte Scripts\Calendario-Castelo.ps1 antes de tentar outra partida.'
                }
                throw "$($app.Name) exibiu erro durante a carga. Consulte a janela e o log do mundo."
            }
        }
        $sockets = @(Get-MuSockets)
        $ready = Test-MuReady $app $sockets
        if (-not $ready) {
            if ([DateTime]::UtcNow -ge $nextMessage) {
                Write-Host "Aguardando $($app.Name). As conexoes locais com SQL podem levar alguns minutos."
                $nextMessage = [DateTime]::UtcNow.AddSeconds(30)
            }
            Start-Sleep -Seconds 4
        }
    } until ($ready -or [DateTime]::UtcNow -ge $limit)
    if (-not $ready) { throw "Tempo excedido em $($app.Name). Conserve a rede isolada e confira os logs. Os processos anteriores permanecem abertos." }
    $sockets | Where-Object Owner -eq $proc.Id | Format-Table Type,IP,Port,Owner | Out-Host
    if ($sockets | Where-Object { $_.Owner -eq $proc.Id -and $_.IP -in '0.0.0.0','::' }) {
        Write-Warning "$($app.Name) escuta em todas as interfaces. Mantenha o firewall ativo e nao permita excecoes."
    }
}
Assert-MuIsolation
$sockets = @(Get-MuSockets)
foreach ($app in $apps) {
    if (-not (Test-MuReady $app $sockets)) { throw "Processo ou porta ausente na conferencia final: $($app.Name)." }
}
Write-Host 'Sete processos e conexoes dos dois mundos confirmados. Confirme o login e a entrada no mapa. Nao abra portas ou permita excecoes.'
if ($Acao -eq 'Jogar') {
    & $PSCommandPath -Acao Cliente -MainLocalConfirmado:$MainLocalConfirmado
    if (-not $?) { exit 1 }
}
