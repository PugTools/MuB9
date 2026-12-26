#requires -Version 5.1
param([switch]$Teste,[switch]$SemBackup)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$portal=Join-Path $root 'PortalLocal'
$src=Join-Path $root 'Hard\Portal'
$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$target=if($Teste){'PortalTeste.exe'}else{'PortalHard.exe'}
if(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($target)) -ErrorAction SilentlyContinue){throw 'Feche o portal dessa versao antes da compilacao.'}
$tmp=Join-Path $env:TEMP ('MU-B9-build-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tmp)
$contas=[IO.File]::ReadAllText("$portal\Contas.cs")
if(!$contas.Contains('private static SqlConnection Abrir()')){throw 'A interface do cadastro mudou.'}
$contas=$contas.Replace('private static SqlConnection Abrir()','internal static SqlConnection Abrir()')
[IO.File]::WriteAllText("$tmp\Contas.cs",$contas,[Text.Encoding]::UTF8)
$argsC=@('/nologo','/target:winexe','/optimize+','/platform:x64','/r:System.Data.dll','/r:System.Net.Http.dll','/r:System.Xml.dll','/r:System.Security.dll','/r:System.Web.Extensions.dll',"/out:$tmp\$target")
if($Teste){$argsC+='/define:HOMOLOGACAO';$argsC+="$src\Teste.cs"}
$argsC+=@("$src\Servidor.cs","$src\Api.cs","$src\HistoricoZen.cs","$root\Hard\Vip\Perfil.cs","$tmp\Contas.cs")
$argsC+=@('/r:System.Xml.Linq.dll',"$src\Campanhas.cs","$src\ProgressoConta.cs","$src\OperacaoHard.cs","$src\CarteiraConta.cs","$src\SegurancaConta.cs","$src\CatalogoItens.cs","$src\SenhaConta.cs","$src\Mercado.cs","$src\ResetConta.cs","$src\MetasConta.cs","$src\JoiasConta.cs","$src\Castelo.cs","$src\Desafios.cs","$src\ExtratoZen.cs","$src\VipEntrega.cs","$src\VipPix.cs","$src\Central.cs")
& $csc @argsC
if($LASTEXITCODE -ne 0){throw 'Falha ao compilar'}
$dst=Join-Path $portal $target
if(!$SemBackup -and (Test-Path -LiteralPath $dst)){
 $backup=Join-Path $root 'Backup\Hard\Builds'
 [void][IO.Directory]::CreateDirectory($backup)
 [IO.File]::Copy($dst,(Join-Path $backup ((Get-Date -Format yyyyMMddHHmmssfff)+'-'+$target)),$false)
}
[IO.File]::Copy("$tmp\$target",$dst,$true)
(Get-FileHash -LiteralPath $dst).Hash
