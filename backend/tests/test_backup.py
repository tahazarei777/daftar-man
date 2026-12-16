import sqlite3
from pathlib import Path

import pytest

from app.backup import create_backup, restore_backup, validate_database_file


def _make_database(path: Path, value: str) -> None:
    with sqlite3.connect(path) as db:
        db.executescript("""
        CREATE TABLE people (id INTEGER PRIMARY KEY, full_name TEXT);
        CREATE TABLE ledger_entries (id INTEGER PRIMARY KEY);
        CREATE TABLE payments (id INTEGER PRIMARY KEY);
        CREATE TABLE cheques (id INTEGER PRIMARY KEY);
        CREATE TABLE activity_logs (id INTEGER PRIMARY KEY);
        PRAGMA user_version=1;
        """)
        db.execute("INSERT INTO people(full_name) VALUES (?)", (value,))


def test_backup_and_restore_validated_sqlite(tmp_path):
    source = tmp_path / "source.sqlite3"
    backup = tmp_path / "backups" / "snapshot.sqlite3"
    target = tmp_path / "target.sqlite3"
    _make_database(source, "before")
    _make_database(target, "current")

    create_backup(source, backup)
    validate_database_file(backup)
    safety_copy = restore_backup(backup, target)

    assert safety_copy is not None and safety_copy.exists()
    with sqlite3.connect(target) as db:
        assert db.execute("SELECT full_name FROM people").fetchone()[0] == "before"
    with sqlite3.connect(safety_copy) as db:
        assert db.execute("SELECT full_name FROM people").fetchone()[0] == "current"


def test_backup_rejects_missing_schema(tmp_path):
    bad = tmp_path / "bad.sqlite3"
    with sqlite3.connect(bad) as db:
        db.execute("CREATE TABLE unrelated (id INTEGER)")
    with pytest.raises(RuntimeError, match="missing required tables"):
        validate_database_file(bad)


def test_android_restore_restarts_api_when_restore_fails(monkeypatch, tmp_path):
    from app import android_entry, backup

    events = []
    monkeypatch.setattr(backup, "validate_database_file", lambda _path: None)

    def fail_restore(_source, _target):
        raise RuntimeError("restore failed")

    monkeypatch.setattr(backup, "restore_backup", fail_restore)
    monkeypatch.setattr(android_entry, "_server_port", 8765)
    monkeypatch.setattr(android_entry, "stop_server", lambda: events.append("stop"))

    def restart(_files_dir, port, _token):
        events.append(("start", port))
        return port

    monkeypatch.setattr(android_entry, "start_server", restart)

    with pytest.raises(RuntimeError, match="restore failed"):
        android_entry.restore_backup(str(tmp_path), str(tmp_path / "invalid.sqlite3"), "test-token")

    assert events == ["stop", ("start", 8765)]
