#requires -Version 5.1
[CmdletBinding()]
param([switch]$VerificarBanco)
$ErrorActionPreference='Stop'
$root='C:\MuB9'
$desktop=[Environment]::GetFolderPath('DesktopDirectory')
$server=Join-Path $root 'Server season 20.2-3'
$mu=Join-Path $server 'Mu Editor'
$ini=Join-Path $mu 'MuEditor.ini'
$vip=Join-Path $root 'Hard\Vip'
$ps="$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
function Get-B9Digest([string]$path){
    (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}
if($VerificarBanco){
    if([Environment]::Is64BitProcess){throw 'Usar o mesmo provedor de 32 bits do editor'}
    foreach($source in 'np:\\.\pipe\sql\query','(local)','.',"lpc:.","lpc:(local)",$env:COMPUTERNAME){
        $db=New-Object -ComObject ADODB.Connection
        try{
            $db.ConnectionTimeout=4
            $db.CommandTimeout=5
            $db.Open("Provider=SQLOLEDB.1;Data Source=$source;Initial Catalog=MuOnline;Integrated Security=SSPI;")
            $row=$db.Execute("SELECT DB_NAME(),CONVERT(varchar(30),CONNECTIONPROPERTY('net_transport')),OBJECT_ID('dbo.Character'),OBJECT_ID('dbo.MEMB_INFO')")
            if($row.Fields.Item(0).Value -eq 'MuOnline' -and $row.Fields.Item(1).Value -in @('Shared memory','Named pipe') -and
               $row.Fields.Item(2).Value -is [int] -and $row.Fields.Item(3).Value -is [int]){
                Write-Output $source
                return
            }
        }catch{ Write-Verbose "Falha no canal $source" }
        finally{if($db.State -eq 1){$db.Close()}}
    }
    throw 'Canal SQL local de 32 bits indisponivel'
}
if(![Environment]::Is64BitProcess -or !(Test-Path "$server\GameServer\GameServer.exe")){throw 'Verifique o destino'}
$zip=Join-Path $desktop 'B9Editores\Editores.zip'
if((Get-B9Digest $zip) -ne 'F403A48F3A2913BCFABABF28DA56278FC5D311C132127E11CF257FBF00218A2B'){throw 'Pacote de editores diferente'}
$src=& "$env:windir\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File $PSCommandPath -VerificarBanco
if($LASTEXITCODE -or !$src -or $src -is [array]){throw 'Nao foi possivel confirmar o canal do SQL'}
"SQLOLEDB.1 x86 OK $src"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipRead=[IO.Compression.ZipFile]::OpenRead($zip)
try{
    if($zipRead.Entries.Count -ne 4656){throw 'Pacote incompleto'}
    $base=$root+'\'
    foreach($e in $zipRead.Entries){
        $dest=[IO.Path]::GetFullPath((Join-Path $root $e.FullName))
        if(!$dest.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)){throw 'Fora da pasta'}
        if(Test-Path -LiteralPath $dest){
            if($dest -eq $ini){continue}
            if((Get-Item -LiteralPath $dest).Length -ne $e.Length){throw "Conflito $dest"}
            $stream=$e.Open()
            try{$hash=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose()}
            if((Get-B9Digest $dest) -ne $hash){throw "Conteudo diferente $dest"}
        }
    }
    $files=0
    foreach($e in $zipRead.Entries){
        $dest=Join-Path $root $e.FullName
        if(![IO.File]::Exists($dest)){
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$dest,$false)
        }
        $files++
    }
    "Arquivos instalados $files"
}finally{$zipRead.Dispose()}
if((Get-B9Digest "$mu\MuEditor.exe") -ne '9FB39BC997596A54E3C87E8B409FF27A39BC3E8251B08413DA7CE0F788EFB34D'){throw 'Versao do editor divergente'}
$raw=[IO.File]::ReadAllText($ini)
if($raw -notmatch '(?m)^RemoteMode=0\s*$' -or $raw -notmatch '(?m)^MU_DB = MuOnline\s*$'){throw 'Verifique o INI'}
$serverLine=($raw -split '\r?\n'|Where-Object {$_ -like 'SERVER = *'})
if($serverLine -eq 'SERVER = np:\\.\pipe\sql\query' -and $serverLine -ne "SERVER = $src"){
    [IO.File]::WriteAllText($ini,$raw.Replace($serverLine,"SERVER = $src"),[Text.Encoding]::ASCII)
}elseif($serverLine -ne "SERVER = $src"){throw 'Preservado INI divergente'}
$panel="$root\Scripts\Painel-Vip.ps1"
$gui="$root\Scripts\MuEditor-Tela.ps1"
$catalog="$root\Ferramentas MU\Consultar itens.html"
$group=Join-Path $desktop 'MU B9 - Administracao'
[void][IO.Directory]::CreateDirectory($group)
$guide=Join-Path $group 'Como administrar o MU B9.txt'
if(!(Test-Path -LiteralPath $guide)){
    Copy-Item -LiteralPath "$PSScriptRoot\Como administrar o MU B9.txt" -Destination $guide
}
$shell=New-Object -ComObject WScript.Shell
function New-B9Link($dir,$name,$target,$arguments,$icon,$description){
    if(!(Test-Path -LiteralPath $target)){throw "Ausente $target"}
    $path=Join-Path $dir "$name.lnk"
    $link=$shell.CreateShortcut($path)
    if((Test-Path -LiteralPath $path) -and ($link.TargetPath -ne $target -or $link.Arguments -ne $arguments)){throw "Preservado $path"}
    $link.TargetPath=$target
    $link.WorkingDirectory=Split-Path $target -Parent
    $link.Arguments=$arguments
    if($icon){$link.IconLocation=$icon}
    $link.Description=$description
    $link.Save()
    $check=$shell.CreateShortcut($path)
    if($check.TargetPath -ne $target -or $check.Arguments -ne $arguments){throw "Link incorreto $path"}
}
$flags='-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File '
foreach($dir in $desktop,$group){
    New-B9Link $dir 'MU - Contas e personagens' $ps ($flags+'"'+$gui+'"') "$mu\MuEditor.exe,0" 'MuEditor com ajuste de tela. Desconecte a conta antes de editar.'
}
New-B9Link $group 'Consultar itens' $catalog '' '' 'Catalogo de itens com busca'
New-B9Link $group 'Pasta do servidor' $server '' '' 'Arquivos da Season 20.2-3'
New-B9Link $group 'Logs do jogo' "$server\GameServer\LOG" '' '' 'Registros do mundo normal'
foreach($url in @(@('Criar conta','https://3.136.153.127/cadastro'),@('Site MU B9','https://3.136.153.127/'))){
    $path=Join-Path $group ($url[0]+'.url')
    if(!(Test-Path $path)){[IO.File]::WriteAllText($path,"[InternetShortcut]`r`nURL=$($url[1])`r`n",[Text.Encoding]::ASCII)}
}
# Reconciliar somente as duas diferencas ja verificadas entre a AWS e o PC.
$profileFile="$vip\perfil.json"
$profile=[IO.File]::ReadAllText($profileFile)
$policy=$profile|ConvertFrom-Json
$key='GameServer\DATA\GameServerInfo - Common.dat'
$before='56280465C741B1BEECF1F70E53B2BD7CC85F88C511669C0CCEBFF1EE67948559'
$after=Get-B9Digest "$server\$key"
if($after -notin @('14732A34349CE099328934D2B948FEAC91F9483638CFA938CE173B5151DE6093','B96EAA28BF0D1ED1B2CBFCB6DC31C5271429D42CA0EF55373859A82F4D369E11')){throw "Common nao previsto $after"}
foreach($prop in $policy.arquivos.psobject.Properties){
    if($prop.Name -ne $key -and (Get-B9Digest "$server\$($prop.Name)") -ne $prop.Value){throw "Verifique $($prop.Name)"}
}
if($policy.arquivos.$key -ne $after){
    if((Get-B9Digest $profileFile) -ne '6D0B3AF97AE7388CFB07D8F34C6047576727F3C0AC079B031523EC8F1D015706'){throw 'Perfil original inesperado'}
    if($policy.arquivos.$key -ne $before -or [regex]::Matches($profile,$before).Count -ne 1){throw 'Perfil VIP diferente'}
    $bytes=[IO.File]::ReadAllBytes($profileFile)
    $pos=[Text.Encoding]::ASCII.GetString($bytes).IndexOf($before)
    if($pos -lt 0){throw 'Perfil inesperado'}
    [Text.Encoding]::ASCII.GetBytes($after).CopyTo($bytes,$pos)
    $tmp=$profileFile+'.'+[guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllBytes($tmp,$bytes)
    [IO.File]::Replace($tmp,$profileFile,[NullString]::Value)
}
& $ps -NoProfile -STA -ExecutionPolicy RemoteSigned -File $panel -Verificar
if($LASTEXITCODE){throw 'Conferir painel VIP'}
foreach($dir in $desktop,$group){
    New-B9Link $dir 'MU - Gerenciar VIP' $ps ($flags+'"'+$panel+'"') "$env:windir\System32\shell32.dll,44" 'Consultar, conceder ou renovar Ouro e Diamante'
}
Get-ChildItem $group -Name

