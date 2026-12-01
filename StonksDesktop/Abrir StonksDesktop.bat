@echo off
chcp 65001 >nul
title Stonks Desktop
cd /d "%~dp0"

rem Stonks Desktop solo necesita Python 3 (no usa librerías externas)
set "PY="
where python >nul 2>nul && python -c "import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)" >nul 2>nul && set "PY=python"
if not defined PY (
  where py >nul 2>nul && py -3 -c "import sys" >nul 2>nul && set "PY=py -3"
)

if not defined PY (
  echo.
  echo  No encuentro Python 3 en este PC.
  echo  Stonks Desktop lo necesita. Es gratis:
  echo.
  echo    1. Se va a abrir la página de descarga de python.org
  echo    2. Instálalo marcando la casilla "Add Python to PATH"
  echo    3. Vuelve a abrir este archivo
  echo.
  start "" "https://www.python.org/downloads/"
  pause
  exit /b 1
)

%PY% stonks_desktop.py %*
pause
