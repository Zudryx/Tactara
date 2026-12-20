@echo off
rem Installs the newest Tactara TEST build for the main game (World of Warcraft\_retail_):
rem a GitHub pre-release that hasn't gone to CurseForge yet. Use "Update Tactara Retail.bat" for normal releases.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-Tactara.ps1" -Retail -Testing %*
echo.
pause
