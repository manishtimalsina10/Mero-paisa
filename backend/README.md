# Mero Paisa — Backend

FastAPI + SQLAlchemy + PostgreSQL backend for the Mero Paisa personal finance app.

## Setup

Requires Python 3.11-3.12 (3.13+ may lack prebuilt wheels for some dependencies)
and a PostgreSQL 15+ server.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env   # then edit DATABASE_URL etc.
```

### Database

Point `DATABASE_URL` in `.env` at a Postgres instance. Easiest options:

- `docker compose up -d postgres` (needs Docker), or
- a Postgres you already have installed (e.g. via Homebrew: `brew install postgresql@15`,
  `brew services start postgresql@15`, then `createdb meropaisa`).

This repo was developed and tested against a throwaway local cluster (not a system
service) at `backend/.devdata/pgcluster` on port 5544 — see `.env` for the exact
connection string used. To reproduce that setup:

```bash
initdb -D .devdata/pgcluster -U meropaisa --auth=trust
pg_ctl -D .devdata/pgcluster -l .devdata/pg.log -o "-p 5544 -k /tmp/meropaisa_pg_sockets -h localhost" start
createdb -h localhost -p 5544 -U meropaisa meropaisa
createdb -h localhost -p 5544 -U meropaisa meropaisa_test   # for pytest
```

Then:

```bash
alembic upgrade head
python -m app.db.seed_defaults   # seeds default income/expense categories
```

### Run

```bash
uvicorn app.main:app --reload
```

Interactive API docs: `http://127.0.0.1:8000/docs`.

### Tests

Tests run against a **separate** database (`DATABASE_URL` with a different db name,
e.g. `meropaisa_test`) and drop/recreate the schema before every test function —
point it at a throwaway database, never at one with real data.

```bash
DATABASE_URL=postgresql+psycopg://meropaisa@localhost:5544/meropaisa_test pytest
```

## Object storage

`STORAGE_PROVIDER=local` (default) writes attachments under `STORAGE_LOCAL_PATH` on
disk — fine for local development, not for production. Set `STORAGE_PROVIDER=s3`
and the `STORAGE_*` S3 credentials to use MinIO / Backblaze B2 / Cloudflare R2 / AWS S3.

## Voice transactions

`SPEECH_PROVIDER=noop` (default) always returns an empty transcript, which pushes the
mobile app to its manual-entry fallback. `/voice/parse` works standalone against any
text (including text from a real STT provider once one is wired up) using a rule-based
Nepali/English parser — see `app/modules/voice/nlu_parser.py`.
