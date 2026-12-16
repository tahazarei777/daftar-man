from __future__ import annotations

import sqlite3

from piccolo.engine.sqlite import SQLiteEngine, TransactionType

from .config import get_database_path

# One shared Piccolo SQLite engine for all five domain tables.
DB_SCHEMA_VERSION = 1
DB_PATH = get_database_path()
DB = SQLiteEngine(path=str(DB_PATH), timeout=30)


async def initialise_database() -> None:
    from piccolo.table import create_db_tables
    from .tables import ActivityLog, Cheque, LedgerEntry, Payment, Person

    await create_db_tables(
        Person,
        LedgerEntry,
        Payment,
        Cheque,
        ActivityLog,
        if_not_exists=True,
    )
    # SQLite's user_version is a compact schema compatibility marker for backup
    # validation. Piccolo continues to own all domain table creation/queries.
    with sqlite3.connect(DB_PATH) as connection:
        current_version = int(connection.execute("PRAGMA user_version").fetchone()[0])
        if current_version > DB_SCHEMA_VERSION:
            raise RuntimeError(
                f"Database schema {current_version} is newer than this app supports ({DB_SCHEMA_VERSION})."
            )
        if current_version == 0:
            connection.execute(f"PRAGMA user_version = {DB_SCHEMA_VERSION}")


async def close_database() -> None:
    # Piccolo closes lazily. Close an exposed pool when the installed engine has one.
    pool = getattr(DB, "_pool", None)
    close = getattr(pool, "close", None)
    if callable(close):
        result = close()
        if hasattr(result, "__await__"):
            await result
