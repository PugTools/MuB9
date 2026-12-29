#requires -Version 5.1
[CmdletBinding()]
param([switch]$ComDados,[string]$IpFixo='3.136.153.127')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$serverName='Server season 20.2-3'
$server=Join-Path $root $serverName
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$dir=Join-Path $env:LOCALAPPDATA "MuB9\AWS\Entrega-$stamp"
$bin=Join-Path $dir 'MU-B9'
$dest=Join-Path $bin $serverName
if(Test-Path -LiteralPath $dir){throw 'Pasta de saida ocupada'}
[void][IO.Directory]::CreateDirectory($dest)
. "$PSScriptRoot\Enderecos.ps1"

function Copy-B9Arquivo([string]$Origem,[string]$NovoNome){
    $f=Get-Item -LiteralPath (Join-Path $root $Origem) -Force
    if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.PSIsContainer){throw "Arquivo invalido $Origem"}
    if(!$NovoNome){$NovoNome=$Origem}
    $dst=Join-Path $bin $NovoNome
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
    [IO.File]::Copy($f.FullName,$dst,$false)
}
function Copy-B9Dados([string]$rel,[string[]]$Tipos){
    $folder=Join-Path $root $rel
    if((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Link encontrado'}
    foreach($f in Get-ChildItem -LiteralPath $folder -Force){
        if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Link encontrado'}
        if($f.PSIsContainer){
            if($f.Name -notmatch '^(Privado|Dados|Laboratorio|laboratorio-dados|Homologacao|Modelo|Execucoes|BANNED_IP|LOG|LOG_.*|.*_LOG|temp|backup)$'){Copy-B9Dados "$rel\$($f.Name)" $Tipos}
        }elseif($f.Extension -in $Tipos -and $f.Name -notmatch '^(desktop\.ini|Teste|Testar-|instancia)'){
            Copy-B9Arquivo "$rel\$($f.Name)"
        }
    }
}
function Test-B9Ocioso {
    $apps=@(Get-Process -Name GameServer,DataServer,EXDataServer,JoinServer,ConnectServer,ChatServer,PortalHard,PortalMU,MuEditor,PortalTeste,'Server Manager - StartUp' -ErrorAction SilentlyContinue)
    if($apps.Count){throw 'Processos de jogo, editor ou portal ativos. Nao foram interrompidos.'}
    $q.CommandText="SELECT (SELECT COUNT_BIG(*) FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)+(SELECT COUNT_BIG(*) FROM dbo.RestoreOffline)+(SELECT COUNT_BIG(*) FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)"
    if([long]$q.ExecuteScalar() -ne 0){throw 'Atividade no SQL. Adie a migracao.'}
}
$esperados=@('DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS')
$processos=@((Get-Content -LiteralPath "$root\Scripts\processes.json" -Raw -Encoding UTF8|ConvertFrom-Json))
if($processos.Count -ne 7){throw 'Perfil do Manager incompleto'}
for($i=0;$i -lt $esperados.Count;$i++){
    $n=$esperados[$i]
    $exe=if($n -eq 'GameServerCS'){'GameServer.exe'}else{"$n.exe"}
    $rel="$serverName\$n\$exe"
    if($processos[$i].path -ne (Join-Path $root $rel) -or $processos[$i].args -or !$processos[$i].run){throw "Perfil divergente em $n"}
    $processos[$i].path="C:\MuB9\$rel"
    Copy-B9Arquivo $rel
    if($n -in 'GameServer','GameServerCS'){
        foreach($dll in 'dpp.dll','libcrypto-1_1-x64.dll','libsodium.dll','libssl-1_1-x64.dll','lua-5.4.4.dll','lua52.dll','opus.dll','ucrtbased.dll','vcruntime140d.dll','zlib1.dll'){Copy-B9Arquivo "$serverName\$n\$dll"}
        Copy-B9Dados "$serverName\$n\DATA" @('.dat')
    }else{
        Copy-B9Arquivo "$serverName\$n\$n.ini"
    }
    foreach($folder in Get-ChildItem -LiteralPath "$server\$n" -Directory|Where-Object Name -match '^(LOG|BANNED_IP|.*_LOG|LOG_.*)$'){
        [void][IO.Directory]::CreateDirectory("$dest\$n\$($folder.Name)")
    }
}
foreach($f in 'Server Manager - StartUp.exe','Runtime INSTALL\VC_redist.x64.exe','ConnectServer\ServerList.dat','EXDataServer\AllowableIpList.txt','DataServer\AllowableIpList.txt','DataServer\BadSyntax.txt','JoinServer\AllowableIpList.txt','JoinServer\AllowConectionManagerList.txt'){
    Copy-B9Arquivo "$serverName\$f"
}
# Nenhuma excecao de hardware da maquina de casa.
[IO.File]::WriteAllLines("$dest\JoinServer\HardwareIdExceptionList.txt",@('0','end'),[Text.Encoding]::ASCII)
Copy-B9Dados "$serverName\Data" @('.xml','.txt','.lua','.att','.dat','.bmd','.hit','.mab','.mapack')
foreach($p in 'Economia','Eventos','Nucleo','Portal','Premios','Transacoes','Vip'){
    Copy-B9Dados "Hard\$p" @('.json','.sql','.css','.html','.js','.cs','.lua','.csv','.ps1')
}
foreach($p in 'Hard\regras.json','PortalLocal\PortalHard.exe','PortalLocal\Contas.cs','PortalLocal\index.html','PortalLocal\portal.css','PortalLocal\portal.js','Portal MU.cmd','Scripts\Portal-Hard.ps1','Scripts\Configurar-ODBC.ps1','Scripts\Montar-Portal.ps1','Scripts\Autorizar-Portal.ps1','Autorizar painel.cmd'){
    Copy-B9Arquivo $p
}
[void][IO.Directory]::CreateDirectory("$bin\Hard\Dados")
if([IO.File]::ReadAllText("$root\Hard\Dados\central-local.txt").Trim() -eq 'MU-B9-CENTRAL-V1-LOCAL'){Copy-B9Arquivo 'Hard\Dados\central-local.txt'}
if(@(Get-ChildItem -LiteralPath "$root\Hard\Dados" -File -Recurse|Where-Object Name -ne 'central-local.txt').Count){throw 'Reconciliar mudancas em Hard\Dados antes da migracao. Nao transferir autorizacoes pessoais.'}
Copy-B9Arquivo 'AWS\Instalar.ps1' 'Instalar.ps1'
Copy-B9Arquivo 'AWS\Iniciar.ps1' 'Iniciar.ps1'
Copy-B9Arquivo 'AWS\Jogo.ps1' 'Jogo.ps1'
[IO.File]::WriteAllText("$bin\B9-DESTINO-AWS.txt",$IpFixo,[Text.Encoding]::ASCII)
[IO.File]::WriteAllText("$bin\Scripts\processes.json",($processos|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
Set-B9Endereco -Pasta $bin -Ipv4 $IpFixo
& "$bin\Jogo.ps1" -ConferirPacote
foreach($d in 'Desafios','Joias','PontosMaster'){[void][IO.Directory]::CreateDirectory("$bin\Hard\Dados\$d")}
if($ComDados){
    $conn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=B9 migracao somente copia')
    try{
        $conn.Open()
        $q=$conn.CreateCommand()
        $q.CommandTimeout=300
        Test-B9Ocioso
        $q.CommandText="SELECT CASE WHEN SERVERPROPERTY('InstanceName') IS NULL AND CONNECTIONPROPERTY('net_transport')='Shared memory' THEN 1 ELSE 0 END"
        if($q.ExecuteScalar() -ne 1){throw 'Instancia inesperada'}
        $sql=Join-Path $dir 'SaidaSQL'
        [void][IO.Directory]::CreateDirectory($sql)
        $acl=Get-Acl -LiteralPath $sql
        $sid=[Security.Principal.NTAccount]::new('NT SERVICE','MSSQLSERVER').Translate([Security.Principal.SecurityIdentifier])
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'ReadAndExecute,Write','ContainerInherit,ObjectInherit','None','Allow'))
        Set-Acl -LiteralPath $sql -AclObject $acl
        [void][IO.Directory]::CreateDirectory("$bin\Bancos")
        foreach($name in 'MuOnline','BattleCore'){
            $bak=Join-Path $sql "B9-Envio-$stamp-$name.bak"
            if(Test-Path -LiteralPath $bak){throw 'Copia existente'}
            $q.Parameters.Clear()
            Test-B9Ocioso
            [void]$q.Parameters.Add('@file',[Data.SqlDbType]::NVarChar,2048)
            $q.Parameters['@file'].Value=$bak
            $q.CommandText="BACKUP DATABASE [$name] TO DISK=@file WITH CHECKSUM, COPY_ONLY; RESTORE VERIFYONLY FROM DISK=@file WITH CHECKSUM"
            [void]$q.ExecuteNonQuery()
            [IO.File]::Copy($bak,"$bin\Bancos\$name.bak",$false)
            if((Get-FileHash -LiteralPath $bak).Hash -ne (Get-FileHash -LiteralPath "$bin\Bancos\$name.bak").Hash){throw 'Falha ao copiar o banco'}
            "SQL $name COPY_ONLY e VERIFYONLY OK"
        }
        Test-B9Ocioso
    }finally{$conn.Dispose()}
}
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$zip=Join-Path $dir 'MuB9.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($bin,$zip,[IO.Compression.CompressionLevel]::Fastest,$false)
$arc=[IO.Compression.ZipFile]::OpenRead($zip)
try{
    foreach($item in $arc.Entries){
        if(!$item.Name){continue}
        if($item.FullName -match '(?i)(\.dmp|\.log|\.dpapi|\.key|\.pfx|\.lock|\.anterior|\.pem|\.lnk)$|(^|[\\/])(Privado|Mu Editor|Backup|\.git|\.aws|laboratorio-dados)([\\/]|$)'){throw 'Entrada nao permitida no ZIP'}
        $s=$item.Open()
        try{if((Get-FileHash -InputStream $s).Hash -ne (Get-FileHash -LiteralPath (Join-Path $bin $item.FullName)).Hash){throw 'Falha de integridade no ZIP'}}finally{$s.Dispose()}
    }
    "ZIP verificado: $($arc.Entries.Count) entradas."
}finally{$arc.Dispose()}
$hash=(Get-FileHash -LiteralPath $zip).Hash
[IO.File]::WriteAllText("$dir\MuB9.sha256",$hash,[Text.Encoding]::ASCII)
if($ComDados){
    $launcher=[IO.File]::ReadAllText("$PSScriptRoot\Transferir.cmd").Replace('HASH_DA_ENTREGA',$hash)
    [IO.File]::WriteAllText("$dir\Instalar MU B9.cmd",$launcher.Replace("~NL~",[Environment]::NewLine),[Text.Encoding]::ASCII)
}
"Pacote privado: $dir"
