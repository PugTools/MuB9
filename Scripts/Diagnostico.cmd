@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0MU-Local.ps1" -Acao Diagnostico
set "resultado=%ERRORLEVEL%"
pause
exit /b %resultado%
