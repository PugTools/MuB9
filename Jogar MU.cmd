@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Scripts\MU-Local.ps1" -Acao Jogar
if errorlevel 1 pause
