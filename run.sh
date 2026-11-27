#!/usr/bin/env bash
# One-click start for macOS / Linux:  ./run.sh   (or: bash run.sh)
# Creates a virtual environment, installs dependencies, sets up .env and the sample database,
# then starts SQLSentinel and opens it in your browser.
set -e
cd "$(dirname "$0")"
PORT="${PORT:-8000}"

PY=python3
command -v python3 >/dev/null 2>&1 || PY=python
if ! command -v "$PY" >/dev/null 2>&1; then
  echo "Python 3.10+ is required: https://www.python.org/downloads/"; exit 1
fi

if [ ! -d venv ]; then
  echo "==> Creating virtual environment"
  "$PY" -m venv venv
fi
# shellcheck disable=SC1091
source venv/bin/activate

if [ ! -f venv/.installed ] || [ requirements.txt -nt venv/.installed ]; then
  echo "==> Installing dependencies (first run takes a minute or two)"
  python -m pip install --upgrade pip -q
  python -m pip install -r requirements.txt -q
  touch venv/.installed
fi

python scripts/setup_env.py

if [ ! -f data/shop.db ]; then
  echo "==> Creating sample database data/shop.db"
  python scripts/make_sample_db.py
fi

URL="http://127.0.0.1:${PORT}"
echo ""
echo "==> SQLSentinel is starting at ${URL}"
echo "    Upload data/shop.db in the sidebar to try it. Press Ctrl+C to stop."
echo ""
( sleep 3; python -m webbrowser "$URL" >/dev/null 2>&1 || true ) &
exec uvicorn app.main:app --host 127.0.0.1 --port "$PORT"
