"""Creates .env from .env.example and asks for a Groq API key if one isn't set yet.

Used by run.sh / run.bat, but safe to run on its own:  python scripts/setup_env.py
"""
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, ".env")
EXAMPLE = os.path.join(ROOT, ".env.example")
PLACEHOLDER = "your_groq_api_key_here"

if not os.path.exists(ENV):
    shutil.copy(EXAMPLE, ENV)
    print("Created .env from .env.example")

with open(ENV, encoding="utf-8") as f:
    text = f.read()

if PLACEHOLDER in text or "GROQ_API_KEY=\n" in text or text.rstrip().endswith("GROQ_API_KEY="):
    print("\nSQLSentinel needs a free Groq API key (https://console.groq.com -> API Keys).")
    key = input("Paste your Groq API key: ").strip()
    if not key:
        raise SystemExit("No key entered. Add it to .env as GROQ_API_KEY=... and run again.")
    lines = [f"GROQ_API_KEY={key}" if line.startswith("GROQ_API_KEY=") else line for line in text.splitlines()]
    with open(ENV, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("Saved the key to .env")
