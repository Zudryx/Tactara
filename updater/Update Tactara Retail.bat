@echo off
rem Double-click to install or update Tactara for the main game (World of Warcraft\_retail_).
rem Add -Force after the .ps1 path to reinstall even if you're up to date.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-Tactara.ps1" -Retail %*
echo.
pause
