#requires -Version 5.1
<#
    Sem parametros, confere a midia oficial. Nao altera o Windows.
    -Instalar exige autorizacao e abre o assistente da Microsoft.
    -Instalar -AceitoTermosMicrosoft usa os termos aceitos pelo operador e mostra o progresso.
    Termos: https://aka.ms/useterms e Midia\1046_PTB_LP\x64\1046\LICENSE.RTF.
#>
[CmdletBinding()]
param([switch] $Instalar, [switch] $AceitoTermosMicrosoft)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root 'Instaladores\Microsoft-SQL2022'
$media = Join-Path $dir 'Midia'
$setup = Join-Path $media 'SETUP.EXE'
$files = [ordered]@{
    'SQLEXPR_x64_PTB.exe' = 'ED056E7A8F540A6273ED2B5DE005473555D80DEEC962ABF912826E6649CCCCC9'
    'Midia\SETUP.EXE' = 'AE79B2780AA832F440D3756BB7181E7AB3F7FCE9C8956791F186E4E6720679E5'
    'Midia\SQLSETUPBOOTSTRAPPER.DLL' = '4C8AAB261E0E9499D8CAAD167F75F21AEFDD4A3FEF5EA701B046C07E994215BD'
    'Midia\SETUP.EXE.CONFIG' = 'D713884D3C5307892633E0DDF9348A4C37D855447A79936F64307CF804D3E3A3'
}
foreach ($entry in $files.GetEnumerator()) {
    $path = Join-Path $dir $entry.Key
    if ((Get-FileHash -LiteralPath $path).Hash -ne $entry.Value) { throw "Hash inesperado em $path." }
    if ($path -match '\.(exe|dll)$') {
        $sig = Get-AuthenticodeSignature -LiteralPath $path
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation,') {
            throw "Assinatura Microsoft nao confirmada em $path."
        }
    }
}
Write-Host 'Midia Express x64 PT-BR 16.0.1000.6 conferida.'
if (-not $Instalar) {
    Write-Host 'Validacao concluida. Nenhuma instalacao iniciada.'
    return
}
if (Get-Service -Name 'MSSQLSERVER','MSSQL$*','SQLBrowser' -ErrorAction SilentlyContinue) {
    throw 'Ja existe servico SQL ou Browser. Revise a instalacao existente sem reinstalar.'
}
if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL') {
    throw 'Ja existe registro de instancia SQL. Revise-o antes de prosseguir.'
}
if (Get-Process -Name 'SCENARIOENGINE','SETUP' -ErrorAction SilentlyContinue) {
    throw 'Outro instalador esta ativo. Aguarde sua conclusao.'
}
$account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$options = '/ACTION=Install /FEATURES=SQLEngine /INSTANCENAME=MSSQLSERVER /TCPENABLED=0 /NPENABLED=0 /BROWSERSVCSTARTUPTYPE=Disabled /SQLSVCSTARTUPTYPE=Automatic /SQLSYSADMINACCOUNTS="' + $account + '"'
if ($AceitoTermosMicrosoft) {
    $options += ' /QS /IACCEPTSQLSERVERLICENSETERMS'
} else {
    Write-Host 'Revise a licenca, desmarque a extensao do Azure e mantenha a instancia padrao e a autenticacao Windows.'
    $options += ' /UIMODE=AutoAdvance'
}
$p = Start-Process -FilePath $setup -WorkingDirectory $media -ArgumentList $options -Verb RunAs -PassThru
$p.WaitForExit()
$summary = Join-Path $env:ProgramFiles 'Microsoft SQL Server\160\Setup Bootstrap\Log\Summary.txt'
if ($p.ExitCode -eq 3010) { throw "O Windows indica reinicializacao pendente. Confira $summary." }
if ($p.ExitCode -ne 0) { throw "Instalador encerrou com codigo $($p.ExitCode). Confira $summary." }
$svc = Get-Service -Name MSSQLSERVER
if ($svc.Status -ne 'Running') { throw 'Verifique o servico MSSQLSERVER antes de configurar os bancos.' }
Write-Host 'MSSQLSERVER esta em execucao. Prossiga com a verificacao local e os bancos.'
