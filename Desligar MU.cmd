@echo off
setlocal
echo Saia do jogo e feche o launcher. O SQL e o portal ficam ligados.
"%SystemRoot%\System32\choice.exe" /C SN /N /M "Solicitar o encerramento dos servidores do MU? [S/N] "
if not "%ERRORLEVEL%"=="1" exit /b 0
call "%~dp0Scripts\Desligar-MU.cmd"
exit /b %ERRORLEVEL%
