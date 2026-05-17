@echo off
setlocal
Title RMV CAPITAL: ORGANIZADOR DE SOBERANIA
color 0A
cd /d "%~dp0"

echo.
echo === RMV CAPITAL: LANZADOR SEGURO ===
echo Este lanzador ejecuta un registro local en modo simulacion.
echo No transfiere fondos reales ni contacta entidades bancarias.
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0TransferirCapitalRMV_Core.ps1"
set EXIT_CODE=%ERRORLEVEL%
echo.
echo Codigo de salida: %EXIT_CODE%
pause
exit /b %EXIT_CODE%
