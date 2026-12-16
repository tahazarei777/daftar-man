from __future__ import annotations

import importlib
import sys
import tempfile
from pathlib import Path

REQUIRED = ("fastapi", "piccolo", "pydantic", "uvicorn", "aiosqlite")


def main() -> int:
    failures = []
    for module_name in REQUIRED:
        try:
            module = importlib.import_module(module_name)
            version = getattr(module, "__version__", "installed")
            print(f"OK  {module_name}: {version}")
        except Exception as exc:
            failures.append(f"{module_name}: {type(exc).__name__}: {exc}")
    if failures:
        print("\nMissing or broken imports:")
        for failure in failures:
            print(f" - {failure}")
        return 2
    try:
        from piccolo.engine.sqlite import SQLiteEngine
        with tempfile.TemporaryDirectory(prefix="daftar-db-check-") as temp_dir:
            engine = SQLiteEngine(path=str(Path(temp_dir) / "probe.sqlite3"), timeout=5)
            print(f"OK  SQLiteEngine: {engine.__class__.__name__}")
        importlib.import_module("app.main")
        importlib.import_module("app.piccolo_app")
        print("OK  FastAPI app and Piccolo app registry import")
    except Exception as exc:
        print(f"FAIL backend initialization: {type(exc).__name__}: {exc}")
        return 3
    print("Backend import validation passed. Run pytest for integration tests.")
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    raise SystemExit(main())
