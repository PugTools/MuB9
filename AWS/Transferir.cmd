@echo off
setlocal
cd /d "%~dp0"
if not exist "%ProgramData%\MuB9-Deploy\origem.txt" (
 echo Abra este arquivo somente no servidor Windows do MU B9 na AWS.
 pause
 exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -Command "$ErrorActionPreference='Stop'; if((Get-CimInstance Win32_OperatingSystem).ProductType -ne 3 -or !(New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Execute como administrador no Windows Server da AWS'};if((Get-FileHash -LiteralPath '.\MuB9.zip').Hash -cne 'HASH_DA_ENTREGA'){throw 'O ZIP da entrega esta incompleto ou alterado'}; if(Test-Path -LiteralPath 'C:\MuB9'){throw 'Pasta existente. Confira a instalacao anterior sem sobrescrever.'}; Expand-Archive -LiteralPath '.\MuB9.zip' -DestinationPath 'C:\MuB9'; & 'C:\MuB9\Instalar.ps1'"
if errorlevel 1 (
 echo A instalacao nao terminou. Nao apague nem substitua as bases.
 pause
 exit /b 1
)
echo Instalacao concluida.
pause
