# DaftarMan Backend

FastAPI + Piccolo ORM + SQLite. Five domain tables: `Person`, `LedgerEntry`, `Payment`, `Cheque`, `ActivityLog`. Money is a positive integer in Toman. Cheques are stored separately and never added to receivable/payable balances. Financial record deletion is soft cancellation; people are archived.

## Development

```powershell
py -3.11 -m venv backend\.venv
.\backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
$env:PYTHONPATH = (Join-Path $PWD 'backend')
$env:DAFTAR_DATABASE_PATH = (Join-Path $PWD 'backend\data\daftar-man.sqlite3')
.\backend\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8765
```

The development interpreter example is not an Android version decision. Build Python must match the Chaquopy app Python major/minor. API docs are at `/api/v1/docs`.

## Schema

Startup creates missing tables using Piccolo `create_db_tables`. The initial Piccolo migration is `app/piccolo_migrations/daftar_man_2026_12_16_initial_schema.py`; from the `backend` directory run `piccolo migrations forwards daftar_man` to register/apply it. The initial migration is intentionally additive and has no destructive reverse migration. `PRAGMA user_version=1` is used only as a database backup compatibility marker. `backend/piccolo_conf.py` and `app/piccolo_app.py` register the tables for Piccolo tooling. SQLite auto migrations are not relied upon; future schema changes must use a reviewed manual migration and must never discard the user database.

## Data migration

When `VITE_USE_API=true`, Vue creates a raw backup of the old `mother-ledger-people` and `mother-ledger-records` localStorage values before invoking `/api/v1/migration/local-storage`. The import is one SQLite IMMEDIATE transaction, only runs when the main tables are empty, and never deletes the browser backup or original keys. If SQLite already contains data, migration is skipped safely.

## Android runtime

`app.android_entry.start_server(files_dir, port=0, local_token=...)` sets the database path under Android's private files directory, binds only to `127.0.0.1`, uses a dynamic port, and waits for FastAPI startup. `android-integration/` contains Kotlin integration templates. Do not mark Android support verified until the existing Gradle/Chaquopy project and Android native wheels have passed the actual emulator/device Proof of Concept.
