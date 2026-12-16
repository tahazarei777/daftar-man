from __future__ import annotations

import argparse
import compileall
import shutil
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser(description="Stage DaftarMan backend for Chaquopy.")
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--android-python", type=Path, default=None)
    args = parser.parse_args()

    root = args.project_root.resolve()
    source = root / "backend" / "app"
    target = args.android_python or root / "android" / "app" / "src" / "main" / "python" / "app"
    target = target.resolve()

    if not (source / "main.py").is_file():
        raise SystemExit(f"Backend source not found: {source / 'main.py'}")
    if not (root / "backend" / "requirements-android.txt").is_file():
        raise SystemExit("backend/requirements-android.txt is missing")
    if not compileall.compile_dir(str(source), quiet=1, force=True):
        raise SystemExit("Python syntax compilation failed")

    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(
        source,
        target,
        dirs_exist_ok=True,
        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "*.sqlite", "*.sqlite3"),
    )
    if not (target / "android_entry.py").is_file():
        raise SystemExit("Chaquopy entry point was not staged")
    print(f"Staged Python backend: {target}")
    print("No SQLite database was copied into the Android source tree.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
