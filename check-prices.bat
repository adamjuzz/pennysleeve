@echo off
title Price check
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js is not installed yet. Get the LTS version from https://nodejs.org
  pause
  exit /b 1
)
node server.js --check
pause
