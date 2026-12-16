"""Initial idempotent DaftarMan schema migration.

This migration intentionally creates missing tables only. It never drops or
recreates existing tables, and has no destructive reverse migration.
"""

from piccolo.apps.migrations.auto.migration_manager import MigrationManager
from piccolo.table import create_db_tables

from app.tables import ActivityLog, Cheque, LedgerEntry, Payment, Person

ID = "2026-12-16T00:00:00:000001"
VERSION = "1.40.0"
DESCRIPTION = "Create the initial five-table DaftarMan SQLite schema"
APP_NAME = "daftar_man"


async def forwards():
    manager = MigrationManager(
        migration_id=ID,
        app_name=APP_NAME,
        description=DESCRIPTION,
    )

    async def create_schema():
        await create_db_tables(
            Person,
            LedgerEntry,
            Payment,
            Cheque,
            ActivityLog,
            if_not_exists=True,
        )

    manager.add_raw(create_schema)
    return manager
