from __future__ import annotations

import sqlite3
from datetime import datetime
from pathlib import Path

SCHEMA_VERSION = 1
REQUIRED_TABLES = {"people", "ledger_entries", "payments", "cheques", "activity_logs"}


def validate_database_file(path: Path) -> None:
    if not path.is_file():
        raise FileNotFoundError(f"Database file not found: {path}")
    with sqlite3.connect(f"file:{path.as_posix()}?mode=ro", uri=True) as db:
        integrity = db.execute("PRAGMA integrity_check").fetchone()
        if not integrity or integrity[0] != "ok":
            raise RuntimeError(f"SQLite integrity check failed: {integrity}")
        version = int(db.execute("PRAGMA user_version").fetchone()[0])
        if version > SCHEMA_VERSION:
            raise RuntimeError(f"Database schema {version} is newer than supported schema {SCHEMA_VERSION}.")
        tables = {row[0] for row in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
        missing = REQUIRED_TABLES - tables
        if missing:
            raise RuntimeError(f"Database is missing required tables: {', '.join(sorted(missing))}")


def create_backup(source: Path, destination: Path) -> Path:
    validate_database_file(source)
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(destination.suffix + ".tmp")
    if temporary.exists():
        temporary.unlink()
    with sqlite3.connect(source) as src, sqlite3.connect(temporary) as dst:
        src.backup(dst)
    validate_database_file(temporary)
    temporary.replace(destination)
    return destination


def restore_backup(backup_path: Path, target: Path) -> Path | None:
    validate_database_file(backup_path)
    target.parent.mkdir(parents=True, exist_ok=True)
    candidate = target.with_suffix(target.suffix + ".restore-check")
    if candidate.exists():
        candidate.unlink()
    with sqlite3.connect(backup_path) as src, sqlite3.connect(candidate) as dst:
        src.backup(dst)
    validate_database_file(candidate)

    safety_copy: Path | None = None
    if target.exists():
        stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
        safety_copy = target.with_name(f"{target.name}.before-restore-{stamp}")
        target.replace(safety_copy)
    try:
        candidate.replace(target)
    except Exception:
        if safety_copy and safety_copy.exists() and not target.exists():
            safety_copy.replace(target)
        raise
    return safety_copy
