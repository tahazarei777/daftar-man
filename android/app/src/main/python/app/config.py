from __future__ import annotations

import os
from pathlib import Path

APP_NAME = "دفتر من"
APP_VERSION = "1.1.0"
API_PREFIX = "/api/v1"
DEFAULT_PORT = int(os.getenv("DAFTAR_PORT", "8765"))
DATABASE_FILENAME = "daftar-man.sqlite3"


def get_database_path() -> Path:
    """Resolve the persistent DB path; Android supplies its private filesDir."""
    configured = os.getenv("DAFTAR_DATABASE_PATH")
    if configured:
        path = Path(configured).expanduser().resolve()
    else:
        path = Path(__file__).resolve().parents[1] / "data" / DATABASE_FILENAME
    path.parent.mkdir(parents=True, exist_ok=True)
    return path
