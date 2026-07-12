@echo off
REM win-clean launcher - make sure we run alongside the modules
set "SCRIPT_DIR=%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%win-clean.ps1"
