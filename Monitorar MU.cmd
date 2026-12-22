@echo off
setlocal
echo Monitor local do MU e backup diario enquanto esta janela estiver aberta.
echo Para encerrar o monitor, pressione Ctrl+C entre as verificacoes.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Scripts\Monitor-Hard.ps1"
set "resultado=%ERRORLEVEL%"
if not "%resultado%"=="0" pause
exit /b %resultado%
