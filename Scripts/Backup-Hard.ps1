#requires -Version 5.1
param([int]$RetencaoDias=14,[switch]$SeNecessario,[switch]$SemSQL)
$ErrorActionPreference='Stop'
if($RetencaoDias -lt 2){throw 'Retencao invalida'}
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'Backup\Hard'
$tag=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$today=$tag.Substring(0,8)
if($SeNecessario -and (Test-Path -LiteralPath $base) -and @(Get-ChildItem -LiteralPath $base -Directory -Filter "$today-*" |Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName 'confirmado.json')}).Count){return}
$dest=Join-Path $base $tag
[void][IO.Directory]::CreateDirectory($dest)
$zip=Join-Path $dest 'configuracao.zip'
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$manifest=@{}
$z=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
try {
 foreach($d in 'Ajustes\Arena','PortalLocal','Scripts','Hard','docs','Monitoramento\Economia','Server season 20.2-3','Distribuicao','Client S20.2-3'){
  $dir=Join-Path $root $d
  if(!(Test-Path -LiteralPath $dir)){continue}
  $paths=if($d -eq 'Client S20.2-3'){
    $cl=(Get-ChildItem -LiteralPath $dir -Directory |Where-Object Name -like '*Base Client S20.2-3' |Select-Object -First 1).FullName
    foreach($rel in 'mu.devs','Data\Local\Eng\Item.bmd','Data\Custom\Lang\English.xml','Data\InGameShopScript\512.2011.006\IBSProduct.txt','Data\InGameShopScript\512.2011.006\IBSCategory.txt','Data\InGameShopScript\512.2011.006\IBSPackage.txt'){Get-Item -LiteralPath (Join-Path $cl $rel)}
  }else{Get-ChildItem -LiteralPath $dir -File -Recurse}
  foreach($f in $paths){
   if($d -eq 'Monitoramento\Economia' -and ($f.Directory.FullName -ne $dir -or $f.Name -notmatch '^\d{4}(0[1-9]|1[0-2])\.jsonl$')){continue}
   if($d -eq 'Hard' -and $f.FullName -match '\\Eventos\\Laboratorio\\' -and $f.Extension -notin '.json','.csv'){continue}
   # Apenas registros diarios de execucao. Listas de configuracao continuam no ZIP.
   if($d -eq 'Server season 20.2-3' -and $f.Directory.Name -match '^(BANNED_IP|LOG_.+)$' -and $f.Name -match '^\d{4}-\d{2}-\d{2}.*\.txt$'){continue}
   if($d -eq 'Hard' -and ($f.Name -like 'invalidado-*.bin' -or $f.Extension -eq '.tmp')){continue}
   if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Name -in 'instancia.txt','instancia-hard.txt','instancia-teste.txt','PortalTeste.exe','autorizacao.bin' -or $f.Name -like 'usado-*.bin' -or $f.FullName -match '\\(.*_LOG|LOG|Execucoes|TestResults|temp|laboratorio-dados|Privado)\\'){continue}
   if($d -eq 'Server season 20.2-3' -and $f.Extension -notin '.xml','.ini','.dat','.lua','.txt','.json','.sql','.bmd','.md','.att'){continue}
   if($d -eq 'Distribuicao' -and $f.Extension -notin '.sha256','.html'){continue}
   $name=$f.FullName.Substring($root.Length+1).Replace('\','/')
   $manifest[$name]=(Get-FileHash -LiteralPath $f.FullName).Hash
   [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,$f.FullName,$name,[IO.Compression.CompressionLevel]::Fastest)
  }
 }
 foreach($f in Get-ChildItem -LiteralPath $root -File |Where-Object Extension -in '.cmd','.md'){
    $manifest[$f.Name]=(Get-FileHash -LiteralPath $f.FullName).Hash
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,$f.FullName,$f.Name)
 }
}finally{$z.Dispose()}
$z=[IO.Compression.ZipFile]::OpenRead($zip)
try{
 if($z.Entries.Count -ne $manifest.Count){throw 'Contagem do ZIP'}
 foreach($e in $z.Entries){
   $s=$e.Open()
   try{if((Get-FileHash -InputStream $s).Hash -ne $manifest[$e.FullName]){throw ('Tente novamente. Arquivo mudou '+$e.FullName)}}finally{$s.Dispose()}
 }
}finally{$z.Dispose()}
$manifest|ConvertTo-Json -Depth 3|Set-Content -LiteralPath "$dest\sha256.json" -Encoding UTF8
$paths=@()
if(!$SemSQL){
 $con=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=master;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Backup local B9')
 try{
  $con.Open()
  $cmd=$con.CreateCommand()
  $cmd.CommandTimeout=300
  $cmd.CommandText="SELECT CONVERT(nvarchar(2000),SERVERPROPERTY('InstanceDefaultBackupPath')) WHERE SERVERPROPERTY('InstanceName') IS NULL"
  $dir=$cmd.ExecuteScalar()
  if(!$dir){throw 'Destino SQL desconhecido'}
  foreach($db in 'MuOnline','BattleCore'){
   $bak=[IO.Path]::Combine($dir,"Hard-$tag-$db.bak")
   $cmd.Parameters.Clear()
   [void]$cmd.Parameters.Add('@path',[Data.SqlDbType]::NVarChar,2048)
   $cmd.Parameters['@path'].Value=$bak
   $cmd.CommandText="BACKUP DATABASE [$db] TO DISK=@path WITH COPY_ONLY,CHECKSUM; RESTORE VERIFYONLY FROM DISK=@path WITH CHECKSUM;"
   [void]$cmd.ExecuteNonQuery()
   $paths+=$bak
   "$db BACKUP COPY_ONLY / VERIFYONLY CHECKSUM OK"
  }
 }finally{$con.Dispose()}
}
$pend=@(Get-ChildItem -LiteralPath $base -Directory|Where-Object {$_.Name -match '^\d{8}-\d{6}-\d{3}$' -and $_.LastWriteTime -lt [datetime]::Now.AddDays(-$RetencaoDias)} | Select-Object -ExpandProperty Name)
$meta=[ordered]@{data=$tag;arquivos=$manifest.Count;sha256=(Get-FileHash -LiteralPath $zip).Hash;sql=$paths;retencaoDias=$RetencaoDias;revisarSemRemover=$pend}
$out=if($SemSQL){'somente-arquivos.json'}else{'confirmado.json'}
$meta | ConvertTo-Json -Depth 4|Set-Content -LiteralPath "$dest\$out" -Encoding UTF8
"$dest | $($manifest.Count) arquivos verificados"
