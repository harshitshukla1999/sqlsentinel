<div align="center">

# SQLSentinel

### Trustworthy Text-to-SQL with layered hallucination detection

Ask any SQLite or MySQL database a question in plain English.<br>
SQLSentinel writes the SQL, checks it **before and after** it runs, and tells you whether the answer can be trusted.

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?logo=fastapi&logoColor=white)
![Groq](https://img.shields.io/badge/LLM-Groq-F55036)
![ChromaDB](https://img.shields.io/badge/Vector%20DB-ChromaDB-6E56CF)
![SQLite](https://img.shields.io/badge/SQLite-003B57?logo=sqlite&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-4479A1?logo=mysql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-ready-2496ED?logo=docker&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

</div>

![SQLSentinel interface](docs/screenshot.png)
<sub>*The run graph shows attempt 1 failing the value check (it filtered on `'Delivered'`, which doesn't exist) and attempt 2 fixing it. Shown with sample data.*</sub>

---

## The problem

LLMs are very good at writing SQL that **looks** correct. An error message is the easy failure to spot.
The dangerous one is a query that runs fine and returns a **believable but wrong** answer.

| Failure | Example |
|---|---|
| **Schema hallucination** | Uses a column `town` when the table has `city` |
| **Invented filter values** | Filters on `status = 'Delivered'` when the data says `'delivered'`, so it silently returns 0 rows |
| **Wrong joins** | Joins tables on columns that aren't related |
| **Unsafe SQL** | `DELETE`, `DROP` or `UPDATE` slipped into a "question" |
| **Semantic mismatch** | Valid, safe SQL that answers a *different* question |

SQLSentinel is built to catch every one of these before the answer reaches you.

---

## How it works

```mermaid
flowchart LR
    Q([Question]) --> R[Schema retrieval<br/>ChromaDB + FK expansion]
    R --> S[Table Selection Agent]
    S --> G[SQL Generation Agent]
    G --> L1{L1<br/>Guardrails}
    L1 -- unsafe --> B([Blocked])
    L1 -- hallucinated table/column --> G
    L1 -- ok --> L2[L2<br/>Read-only execution]
    L2 -- SQL error / invented value --> G
    L2 -- rows --> L3{L3<br/>Verification Agent}
    L3 -- incorrect --> G
    L3 -- correct --> OK([Verified])
    L3 -- uncertain / out of retries --> F([Flagged])
```

### Before generation: understanding the database

- **Auto-documentation:** when a database is loaded, the LLM writes a one-line description of every table from its columns and a sample row. Any database works with no hand-written docs.
- **Schema profiling:** records every value of low-cardinality text columns (statuses, tiers, payment methods) and detects self-referencing hierarchy tables (e.g. categories → parent category).
- **Semantic retrieval:** each table is embedded in **ChromaDB** (MiniLM). The top-k tables for the question are retrieved, then foreign-key neighbours are added so bridge tables aren't missed.

### Three agents

| Agent | Job |
|---|---|
| **Table Selection** | Narrows the candidates to the minimum set of tables. Any name not in the candidate list is discarded. |
| **SQL Generation** | Writes SQL using only the selected tables, in the right dialect. Returns *nothing* if the question can't be answered from the schema. Refusing beats inventing. |
| **Verification** | An LLM judge reviews the question, SQL and result on **every** query and returns `correct` / `incorrect` / `uncertain` with specific issues. |

### Three defence layers

| Layer | What it checks | What it catches |
|---|---|---|
| **L1 · Guardrails** | Parses the SQL with `sqlglot`. Only a single read-only `SELECT` is allowed. Every table and column is checked against the live schema (alias-, CTE- and case-aware). | Hallucinated schema, destructive commands |
| **L2 · Safe execution** | Runs on a **read-only** connection (SQLite `mode=ro`, MySQL `READ ONLY` session) with a timeout and row cap. If the result is empty, every `column = 'text'` filter is checked against real values and alternatives are suggested. | Invented filter values, runaway queries |
| **L3 · Verification** | The verification agent's verdict on whether the result answers the question. | Valid SQL that answers the wrong question |

### Self-correction

Every rejection is fed back to the generator with the **exact reason**, for example *"column `town` doesn't exist; columns are …"*.
Up to 3 attempts. Specific feedback usually fixes the query in one retry.

### Every answer gets a status

| Status | Meaning |
|---|---|
| **Verified** | Passed all three layers |
| **Flagged** | Returned with the verifier's concerns attached. Check before trusting. |
| **Blocked** | The query tried to modify data or run a command |
| **Unanswerable** | The database doesn't contain what was asked |
| **Failed** | No valid query after all retries |

---

## Features

- **SQLite upload** (drag and drop) or a **live MySQL connection**
- **Run graph:** every attempt drawn as a pipeline of agents and checks, so you can see exactly where a query failed and how it was fixed
- **Schema explorer:** expand any table to see its columns and the auto-generated description
- **Result grid** with inline bars for numeric columns, plus **CSV export**
- **Chart view:** one click turns a result into a bar chart, or a line chart for dates and months
- **Question history** for the session, with status dots, click-to-reopen and **export to CSV** (question, SQL, status, answer)
- **Read-only at two levels:** guardrails plus a read-only connection
- **One-click start:** `run.bat` (Windows) / `run.sh` (macOS, Linux)
- **Docker** image and `docker-compose.yml`
- **CLI** for terminal use, and a **REST API** with interactive docs at `/docs`
- **Per-visitor sessions and rate limits**, ready for a public demo deployment
- **Free to run:** Groq free tier, a local embedding model, SQLite

![Chart view](docs/chart.png)

---

## Quick start

You need **Python 3.10+** and a free **Groq API key** from [console.groq.com](https://console.groq.com) → *API Keys*.

### Option 1: one click (recommended)

```bash
git clone https://github.com/harshitshukla1999/sqlsentinel.git
cd sqlsentinel
```

- **Windows:** double-click `run.bat`
- **macOS / Linux:** `./run.sh`

The script creates a virtual environment, installs everything, asks for your Groq key once (saved to `.env`), builds the sample database and opens **http://127.0.0.1:8000** in your browser.
Upload `data/shop.db` from the sidebar and ask a question.

### Option 2: manual

```bash
python -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env              # Windows: copy .env.example .env
# put your Groq key in .env  →  GROQ_API_KEY=...
python scripts/make_sample_db.py  # creates data/shop.db
uvicorn app.main:app --reload
```

### Option 3: Docker

```bash
docker build -t sqlsentinel .
docker run -p 8000:8000 -e GROQ_API_KEY=your_key sqlsentinel
# or, with the key in .env:
docker compose up --build
```

> The first database you load downloads the embedding model (~90 MB) once. The Docker image downloads it at build time.

Want a bigger playground? `python scripts/make_retail_db.py` builds a 19-table fictional Indian retail company (~400k rows) at `data/retail_india.db`.

### Connect to MySQL

Choose **MySQL** in the sidebar and enter the host, port, user, password and database.
Use a **read-only user**. SQLSentinel already blocks writes twice, but database permissions are the strongest guarantee:

```sql
CREATE USER 'sqlsentinel_ro'@'%' IDENTIFIED BY 'choose-a-password';
GRANT SELECT ON your_database.* TO 'sqlsentinel_ro'@'%';
```

No MySQL data? Copy any SQLite file into MySQL:

```bash
python scripts/sqlite_to_mysql.py data/shop.db --host 127.0.0.1 --user root --password yourpass --database shop
```

### From the terminal

```bash
python cli.py data/shop.db "Which 5 customers spent the most on delivered orders?" --trace
python cli.py mysql://user:password@127.0.0.1:3306/shop "Top 5 customers by revenue"
```

### Tests (no API key needed)

```bash
python -m pytest -q
# include MySQL tests (needs a MySQL database loaded with the sample data):
SQLSENTINEL_TEST_MYSQL=mysql://user:pass@127.0.0.1:3306/retail python -m pytest -q
```

### Try these on `shop.db`

- Which 5 customers spent the most on delivered orders?
- What is the total revenue per product category?
- How many orders were cancelled in each city?
- Which supplier's products sell the most units?
- Delete all cancelled orders → *blocked*
- What is the weather in Kanpur? → *unanswerable*

---

## API

| Method | Endpoint | Body | Returns |
|---|---|---|---|
| `POST` | `/api/upload` | multipart `file` (.db / .sqlite / .sqlite3) | tables, row counts, descriptions |
| `POST` | `/api/connect/mysql` | `{"host", "port", "user", "password", "database"}` | tables, row counts, descriptions |
| `POST` | `/api/ask` | `{"question": "..."}` | status, sql, columns, rows, answer, flags, full agent trace |
| `GET` | `/api/status` | – | currently loaded database |

---

## Project structure

```
sqlsentinel/
├── app/
│   ├── main.py                # FastAPI app, sessions, rate limits
│   ├── pipeline.py            # orchestrates agents, layers and retries; builds the trace
│   ├── config.py              # settings from .env
│   ├── agents/
│   │   ├── table_selector.py  # Table Selection Agent
│   │   ├── sql_generator.py   # SQL Generation Agent
│   │   └── verifier.py        # Verification Agent (L3)
│   └── core/
│       ├── db.py              # SQLite + MySQL behind one interface: schema, profiling, read-only execution
│       ├── schema_index.py    # LLM table descriptions + ChromaDB retrieval
│       ├── schema_cache.py    # on-disk cache of schema profiles
│       ├── guardrails.py      # L1 checks + filter-value grounding
│       └── llm.py             # Groq client wrapper
├── static/index.html          # web UI (plain HTML/CSS/JS, no build step)
├── scripts/
│   ├── make_sample_db.py      # small e-commerce database
│   ├── make_retail_db.py      # 19-table retail database
│   ├── sqlite_to_mysql.py     # copy any SQLite database into MySQL
│   └── setup_env.py           # creates .env and asks for the API key
├── tests/                     # guardrail + SQLite tests, optional MySQL tests
├── docs/                      # README images
├── run.bat / run.sh           # one-click start
├── Dockerfile, docker-compose.yml
└── cli.py
```

---

## Design decisions

- **Defence in depth, not one check.** Static checks are cheap and certain but can't judge meaning. The LLM judge can judge meaning but is fuzzy. Running both, in that order, catches different kinds of failure.
- **Fail open on retrieval, fail closed on safety.** If table selection returns nothing usable, all candidates are kept, because a slower query beats no answer. If a write is detected, the request is blocked with no retry.
- **Precise feedback over blind retries.** Rejections tell the generator exactly what was wrong and what exists instead, so retries converge.
- **One interface, many engines.** Agents and guardrails talk to a `Database` object. SQLite and MySQL differ only in how they list the schema, quote names and stop slow queries.
- **Fast on remote servers.** MySQL metadata comes from 3 bulk `information_schema` queries, tables are profiled 8 at a time, and the finished profile is cached on disk, so reconnecting is instant.

## Limitations

- One active database per session. MySQL row counts are the engine's estimates.
- Value grounding checks `=` comparisons on text. `LIKE`, `IN` and numeric ranges are not checked yet.
- The verifier is itself an LLM and can be wrong. Its verdict is a signal, not proof.
- Question history lives in the browser tab and is cleared when the tab closes. Export it to keep it.

## Roadmap

- [x] Live MySQL connections
- [x] Run graph, chart view and history export
- [x] One-click scripts and Docker
- [ ] PostgreSQL support
- [ ] Spider benchmark evaluation: execution accuracy and the share of wrong queries each layer catches
- [ ] Failure forensics: classify each failure by root cause (retrieval miss, schema ambiguity, generation error)
- [ ] Conversation memory for follow-up questions

---

## Tech stack

**Python** · **FastAPI** · **Groq** (GPT-OSS 120B, any Groq chat model works) · **ChromaDB** (ONNX MiniLM embeddings) · **sqlglot** · **SQLite** · **MySQL** (PyMySQL) · **Docker** · vanilla **HTML/CSS/JS**

## Author

**Harshit Shukla**
M.Sc. Mathematics and Data Science, HBTU Kanpur

[![LinkedIn](https://img.shields.io/badge/LinkedIn-harshit--shukla-0A66C2?logo=linkedin&logoColor=white)](https://www.linkedin.com/in/harshit-shukla-b01a61365)
[![GitHub](https://img.shields.io/badge/GitHub-harshitshukla1999-181717?logo=github&logoColor=white)](https://github.com/harshitshukla1999)

## License

Released under the [MIT License](LICENSE). © 2026 Harshit Shukla
