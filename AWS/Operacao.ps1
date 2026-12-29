#requires -Version 5.1
#requires -RunAsAdministrator
param([ValidateSet('Instalar','Vigiar','Pausar','Retomar','Estado','ChecarVazio')][string]$Modo='Estado')
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root='C:\MuB9'
$dir='C:\Program Files\MuB9-Operacao'
$file="$dir\Operacao.ps1"
$task='MuB9-Operacao'
$pause="$dir\manutencao.flag"
$log="$dir\historico.log"
$state="$dir\estado.txt"
$ps="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
if((Get-Content C:\ProgramData\MuB9-Deploy\origem.txt -Raw).Trim() -ne 'MU-B9-WIN2022-OHIO' -or (Get-CimInstance Win32_OperatingSystem).ProductType -ne 3){throw 'Maquina incorreta'}
Set-Location $root
function Write-Registro([string]$msg){
 if((Test-Path $log) -and (Get-Item $log).Length -gt 2MB){Move-Item -LiteralPath $log -Destination "$log.1" -Force}
 Add-Content -LiteralPath $log -Value ("$(Get-Date -Format s) "+$msg) -Encoding UTF8
}
function Test-Vazio {
 $q=sqlcmd -S lpc:. -E -d MuOnline -b -h -1 -W -Q "SET NOCOUNT ON;SELECT (SELECT COUNT_BIG(*) FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)+(SELECT COUNT_BIG(*) FROM dbo.RestoreOffline)+(SELECT COUNT_BIG(*) FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)"
 if($LASTEXITCODE -ne 0 -or "$q".Trim() -ne '0'){throw 'Atividade no SQL'}
 if(Get-NetTCPConnection -State Established|Where-Object LocalPort -in 44405,55901,55919){throw 'Conexao de jogo'}
 foreach($p in Get-Process GameServer -ErrorAction SilentlyContinue){
  if($p.MainWindowTitle -notmatch 'PlayerCount\s*:\s*0/\d+.*OffAttack:\s*0\s*-\s*OffStore:\s*0\)'){throw 'Atividade ou janela nao verificavel'}
 }
 'SEM ATIVIDADE'
}
switch($Modo){
 'ChecarVazio'{Test-Vazio;return}
 'Instalar'{
  if((Test-Path $dir) -or (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue)){throw 'Instalacao anterior detectada'}
  if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -notmatch '-500$'){throw 'Perfil incorreto'}
  & "$root\Scripts\Configurar-ODBC.ps1"
  & "$root\Jogo.ps1"
  New-Item -ItemType Directory -Path $dir|Out-Null
  & icacls.exe $dir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F'|Out-Null
  if($LASTEXITCODE){throw 'ACL'}
  Copy-Item -LiteralPath $PSCommandPath -Destination $file
  $action=New-ScheduledTaskAction -Execute $ps -WorkingDirectory $dir -Argument ('-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "'+$file+'" Vigiar')
  $principal=New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType S4U -RunLevel Highest
  $settings=New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 2) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
  $triggers=@((New-ScheduledTaskTrigger -AtStartup),(New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 5)))
  Register-ScheduledTask -TaskName $task -Action $action -Principal $principal -Settings $settings -Trigger $triggers -Description 'MU B9 - partida e recuperacao, sem login'|Out-Null
  foreach($cmd in 'Estado','Pausar','Retomar'){
   $path=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) "MU B9 - $cmd automacao.lnk"
   if(Test-Path $path){continue}
   $shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut($path)
   $shortcut.TargetPath=$ps
   $shortcut.Arguments='-NoProfile -NoExit -ExecutionPolicy RemoteSigned -File "'+$file+'" '+$cmd
   $shortcut.WorkingDirectory=$dir
   $shortcut.Save()
  }
  Start-ScheduledTask -TaskName $task
  return
 }
 'Pausar'{Set-Content $pause (Get-Date -Format s);'Pausa solicitada. Aguarde PAUSADO no estado. O jogo continua ligado.';return}
 'Retomar'{if(Test-Path $pause){Remove-Item -LiteralPath $pause};Start-ScheduledTask -TaskName $task;'Supervisao retomada';return}
 'Estado'{
  Get-ScheduledTask -TaskName $task|Format-Table TaskName,State
  $listening=Get-NetTCPConnection -State Listen
  $ready=0
  $items=(Get-Content "$root\Scripts\processes.json" -Raw|ConvertFrom-Json)
  $ports=55960,55981,55970,44405,55980,55901,55919
  for($i=0;$i -lt 7;$i++){
   $process=Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($items[$i].path)) -ErrorAction SilentlyContinue|Where-Object Path -eq $items[$i].path
   if(!$process){ "Aguardando $($items[$i].name)" }
   elseif($listening|Where-Object {$_.OwningProcess -eq $process.Id -and $_.LocalPort -eq $ports[$i]}){$ready++}
   else{"Carregando ou sem escuta: $($items[$i].name) desde $($process.StartTime)"}
  }
  "Agora: $ready/7 processos com porta ativa"
  if(Test-Path $state){"Ultima verificacao: $(Get-Content $state -Raw)"}
  if(Test-Path $log){Get-Content $log -Tail 8}
  Get-Process GameServer,PortalHard -ErrorAction SilentlyContinue|Format-Table Name,Id,SessionId,MainWindowTitle -Wrap
  return
 }
}
if($PSCommandPath -ne $file){throw 'Usar a tarefa instalada'}
$ports=55960,55981,55970,44405,55980,55901,55919
$items=@((Get-Content "$root\Scripts\processes.json" -Raw|ConvertFrom-Json))
$names='DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS'
if($items.Count -ne 7){throw 'Lista incorreta'}
for($i=0;$i -lt 7;$i++){
 $name=$names[$i]
 $exe=if($i -eq 6){'GameServer'}else{$name}
 if($items[$i].path -ne "$root\Server season 20.2-3\$name\$exe.exe"){throw "Caminho incorreto $name"}
}
function Test-Saude {
 $sockets=Get-NetTCPConnection -State Listen
 for($i=0;$i -lt 7;$i++){
  $proc=@(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($items[$i].path)) -ErrorAction SilentlyContinue|Where-Object Path -eq $items[$i].path)
  if($proc.Count -gt 1){throw "Duplicado $($names[$i])"}
  if(!$proc.Count){return $false}
  if(!($sockets|Where-Object {$_.LocalPort -eq $ports[$i] -and $_.OwningProcess -eq $proc[0].Id})){throw "Sem escuta $($ports[$i])"}
 }
 return $true
}
$last=''
$next=[datetime]::MinValue
$today=''
Set-Content $state "$(Get-Date -Format s) INICIANDO"
Write-Registro 'Iniciando supervisor'
while($true){
 try{
  if(Test-Path $pause){$msg='PAUSADO'}else{
   foreach($svc in 'MSSQLSERVER','B9Jogadores','B9Https'){
    if((Get-Service $svc).Status -eq 'Stopped'){Write-Registro "Iniciando $svc";Start-Service $svc}
   }
   $date=Get-Date -Format yyyyMMdd
   if($today -ne $date){
    & "$root\Scripts\Configurar-ODBC.ps1"
    & "$root\Jogo.ps1"
    $today=$date
   }
   $portal=@(Get-Process PortalHard -ErrorAction SilentlyContinue|Where-Object Path -eq "$root\PortalLocal\PortalHard.exe")
   if($portal.Count -gt 1){throw 'Portal duplicado'}
   if(!$portal.Count){
    Write-Registro 'Iniciando PortalHard'
    & "$root\Scripts\Portal-Hard.ps1" -SemNavegador|Out-Null
   }
   if(!(Test-Saude)){
    if((Get-Date) -lt $next){throw 'Aguardando nova tentativa'}
    if(Test-Path $pause){continue}
    $next=(Get-Date).AddMinutes(3)
    Set-Content $state "$(Get-Date -Format s) CARREGANDO MU"
    Write-Registro 'Recuperando processos ausentes'
    & "$root\Iniciar.ps1"
    if(!(Test-Saude)){throw 'Partida parcial'}
    $next=[datetime]::MinValue
   }
   $pair=(Get-Content "$root\PortalLocal\instancia-hard.txt" -Raw).Trim()
   if($pair -notmatch '^(\d+) (\d+)$'){throw 'Registro do portal'}
   $procId=[int]$Matches[1];$port=[int]$Matches[2]
   if((Get-Process -Id $procId).Path -ne "$root\PortalLocal\PortalHard.exe"){throw 'PID do portal'}
   $null=Get-NetTCPConnection -LocalAddress 127.0.0.1 -LocalPort $port -State Listen -OwningProcess $procId
   $health=Invoke-RestMethod "http://127.0.0.1:$port/api/status" -TimeoutSec 8
   if(!$health.sql -or !$health.jogo -or !$health.mundoCS -or $health.teste){throw 'Status incompleto no portal'}
   $null=Get-NetTCPConnection -LocalPort 443 -State Listen
   $msg='OK | SQL | MU 7/7 | PortalHard | B9Jogadores | HTTPS 443'
  }
 }catch{$msg='ALERTA '+$_.Exception.Message}
 if($last -ne $msg){Write-Registro $msg;$last=$msg}
 Set-Content -LiteralPath $state -Value "$(Get-Date -Format s) $msg"
 Start-Sleep -Seconds 30
}
