@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0cyber9.ps1" %*
set "CYBER9_EXIT=%ERRORLEVEL%"
if "%~1"=="" pause
exit /b %CYBER9_EXIT%
