#requires -Version 5.1
[CmdletBinding()]
param([switch]$Aplicar,[switch]$AWS)
$ErrorActionPreference='Stop'
$root=if($AWS){'C:\MuB9'}else{(Resolve-Path "$PSScriptRoot\..\..").Path}
$server=Join-Path $root 'Server season 20.2-3'
function Get-Digest([byte[]]$bytes){
 $sha=[Security.Cryptography.SHA256]::Create()
 try{[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}finally{$sha.Dispose()}
}
function Test-IdleB9 {
 $q=sqlcmd -S lpc:. -E -d MuOnline -b -h -1 -W -Q "SET NOCOUNT ON;SELECT (SELECT COUNT_BIG(*) FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)+(SELECT COUNT_BIG(*) FROM dbo.RestoreOffline)+(SELECT COUNT_BIG(*) FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)"
 if($LASTEXITCODE -ne 0 -or "$q".Trim() -ne '0'){throw 'Ha atividade no SQL'}
 $c=Get-NetTCPConnection -State Established -ErrorAction Stop|Where-Object LocalPort -in 44405,55901,55919
 if($c){throw 'Ha conexoes de jogo'}
 foreach($p in Get-Process GameServer -ErrorAction SilentlyContinue){
  if($p.MainWindowTitle -notmatch 'PlayerCount\s*:\s*0/\d+.*OffAttack:\s*0\s*-\s*OffStore:\s*0\)'){throw 'Jogadores ou loja no mundo'}
 }
}
function Write-AtomicB9($path,[byte[]]$bytes){
 $tmp=$path+'.'+[guid]::NewGuid().ToString('N')
 [IO.File]::WriteAllBytes($tmp,$bytes)
 [IO.File]::Replace($tmp,$path,[NullString]::Value)
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::OpenRead("$PSScriptRoot\Spots.zip")
function Read-SpotB9([string]$key) {
 $entry=$zip.GetEntry($key)
 if(!$entry -or $entry.Length -gt 16000000){throw "Entrada invalida $key"}
 $stream=$entry.Open()
 $ms=[IO.MemoryStream]::new()
 try{$stream.CopyTo($ms);return ,$ms.ToArray()}finally{$ms.Dispose();$stream.Dispose()}
}
$pending=@()
$seen=@{}
try{
 $list=[Text.Encoding]::ASCII.GetString((Read-SpotB9 'manifesto.json'))|ConvertFrom-Json
 if($list.Count -ne 63){throw 'Manifesto incompleto'}
 foreach($m in $list){
  $rel=$m.caminho
  if($rel -notin @('Server season 20.2-3\Data\MiniMap.txt','Server season 20.2-3\Data\LangManager.xml') -and $rel -notmatch '^Server season 20\.2-3\\Data\\Monster\\MonsterSetBase\\\d{3} - [^\\/:]+\.xml$' -and $rel -ne 'Hard\Economia\atlas.json'){throw "Caminho $rel"}
  if($seen[$rel]){throw 'Duplicado'}
  $seen[$rel]=$true
  $path=Join-Path $root $rel
  $old=[IO.File]::ReadAllBytes($path)
  $new=Read-SpotB9 ($rel.Replace('\','/'))
  if((Get-Digest $new) -ne $m.depois){throw "Pacote divergente $rel"}
  $hash=Get-Digest $old
  if($hash -eq $m.depois){continue}
  if($hash -ne $m.antes){throw "Original divergente $rel"}
  $pending+=@{Nome=$path;Antes=$old;Novo=$new;Hash=$m.depois}
 }
}finally{$zip.Dispose()}
"Validados $($list.Count) arquivos, pendentes $($pending.Count)"
if(!$Aplicar -or !$pending.Count){return}
$apps=@('GameServerCS','GameServer'|ForEach-Object {Join-Path $server "$_\GameServer.exe"})
if($AWS){
 Test-IdleB9
 if(@(Get-Process GameServer -ErrorAction Stop).Count -ne 2){throw 'Verificar os processos'}
 foreach($exe in $apps){if(!(Get-Process GameServer|Where-Object Path -eq $exe)){throw 'Caminho incorreto'}}
 if(!('B9.Windows' -as [type])){
 Add-Type -Namespace B9 -Name Windows -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")]public static extern bool ShowWindowAsync(System.IntPtr h, int c);[System.Runtime.InteropServices.DllImport("user32.dll")]public static extern bool SetForegroundWindow(System.IntPtr h);'
 }
}elseif(Get-Process GameServer -ErrorAction SilentlyContinue){throw 'Jogo local em uso'}
$closed=@()
try{
 if($AWS){
  foreach($exe in $apps){
   $p=Get-Process GameServer|Where-Object Path -eq $exe
   Test-IdleB9
   [void][B9.Windows]::ShowWindowAsync($p.MainWindowHandle,9)
   [void][B9.Windows]::SetForegroundWindow($p.MainWindowHandle)
   Start-Sleep -Milliseconds 550
   if(!$p.CloseMainWindow() -or !$p.WaitForExit(150000)){throw 'Fechar normalmente pela janela'}
   $closed+=@($exe)
  }
  Test-IdleB9
 }
 $written=@()
 try{
  foreach($a in $pending){
   if((Get-FileHash -LiteralPath $a.Nome).Hash -ne (Get-Digest $a.Antes)){throw "Arquivo alterado $($a.Nome)"}
   Write-AtomicB9 $a.Nome $a.Novo
   $written+=@($a)
   if((Get-FileHash -LiteralPath $a.Nome).Hash -ne $a.Hash){throw 'Verificar gravacao'}
  }
  "Aplicados e conferidos $($written.Count) arquivos"
 }catch{
  foreach($a in $written){Write-AtomicB9 $a.Nome $a.Antes}
  throw
 }
}finally{
 [array]::Reverse($closed)
 foreach($exe in $closed){
  if(!(Get-Process GameServer -ErrorAction SilentlyContinue|Where-Object Path -eq $exe)){
    $new=Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent) -WindowStyle Minimized -PassThru -ErrorAction Continue
    "Iniciado $exe PID $($new.Id)"
    if($exe -eq $apps[1]){Start-Sleep -Seconds 15}
  }
 }
}
