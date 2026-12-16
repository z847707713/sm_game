@echo off
rem Byline demo launcher - double-click to play.
rem Optional: run.bat test | data | editor | shots
setlocal
chcp 65001 >nul
cd /d "%~dp0"

set "PS="
where pwsh >nul 2>nul && set "PS=pwsh"
if not defined PS (
  where powershell >nul 2>nul && set "PS=powershell"
)
if not defined PS (
  echo [error] PowerShell not found.
  pause
  exit /b 1
)

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1" %*
set "CODE=%ERRORLEVEL%"
if not "%CODE%"=="0" (
  echo.
  echo [error] exit code %CODE%
  pause
)
exit /b %CODE%
