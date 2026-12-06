@echo off
setlocal
rem Instalador de Labcron para Windows: doble clic. Las opciones pasan tal cual (-Revisar, -Actualizar, -Reparar, -Desinstalar).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar.ps1" %*
echo.
pause
endlocal
