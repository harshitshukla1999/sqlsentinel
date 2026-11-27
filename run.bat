@echo off
REM One-click start for Windows: double-click run.bat
REM Creates a virtual environment, installs dependencies, sets up .env and the sample database,
REM then starts SQLSentinel and opens it in your browser.
setlocal
cd /d "%~dp0"
if "%PORT%"=="" set PORT=8000

where python >nul 2>nul
if errorlevel 1 (
  echo Python 3.10+ is required: https://www.python.org/downloads/
  echo Tick "Add python.exe to PATH" during installation.
  pause
  exit /b 1
)

if not exist venv (
  echo ==^> Creating virtual environment
  python -m venv venv
)
call venv\Scripts\activate.bat

if not exist venv\.installed (
  echo ==^> Installing dependencies ^(first run takes a minute or two^)
  python -m pip install --upgrade pip -q
  python -m pip install -r requirements.txt -q
  if errorlevel 1 (
    echo Installing dependencies failed. See the messages above.
    pause
    exit /b 1
  )
  echo done> venv\.installed
)

python scripts\setup_env.py
if errorlevel 1 (
  pause
  exit /b 1
)

if not exist data\shop.db (
  echo ==^> Creating sample database data\shop.db
  python scripts\make_sample_db.py
)

echo.
echo ==^> SQLSentinel is starting at http://127.0.0.1:%PORT%
echo     Upload data\shop.db in the sidebar to try it. Press Ctrl+C to stop.
echo.
start "" /b cmd /c "timeout /t 4 /nobreak >nul & start http://127.0.0.1:%PORT%"
uvicorn app.main:app --host 127.0.0.1 --port %PORT%
pause
