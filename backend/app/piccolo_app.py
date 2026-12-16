from pathlib import Path

from piccolo.conf.apps import AppConfig

from .tables import ActivityLog, Cheque, LedgerEntry, Payment, Person

APP_CONFIG = AppConfig(
    app_name="daftar_man",
    migrations_folder_path=str(Path(__file__).parent / "piccolo_migrations"),
    table_classes=[Person, LedgerEntry, Payment, Cheque, ActivityLog],
    migration_dependencies=[],
    commands=[],
)
