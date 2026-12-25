@echo off
title Card value app
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js is not installed yet.
  echo Get the LTS version from https://nodejs.org, install it, then open this file again.
  pause
  exit /b 1
)
node -e "process.exit(parseInt(process.versions.node)>=18?0:1)"
if errorlevel 1 (
  echo Your Node.js is too old. Get the LTS version from https://nodejs.org
  pause
  exit /b 1
)
if not exist ".env" (
  copy ".env.example" ".env" >nul
  echo Made a file called .env. Your keys go in there. See README.md.
)
start "" cmd /c "timeout /t 3 >nul & start http://localhost:3000"
node server.js %*
pause
