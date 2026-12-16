from __future__ import annotations

import argparse
import ast
import shutil
from pathlib import Path


def validate_python_source(source: Path) -> None:
    for path in sorted(source.rglob("*.py")):
        if "__pycache__" in path.parts:
            continue
        try:
            ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
        except (OSError, SyntaxError) as error:
            raise SystemExit(f"Python source validation failed for {path}: {error}") from error


def copy_python_package(source: Path, target: Path) -> None:
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(
        source,
        target,
        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "*.pyo", "*.sqlite", "*.sqlite3", "*.db"),
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Stage the canonical DaftarMan backend for Chaquopy.")
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument(
        "--android-python",
        type=Path,
        default=None,
        help="Path to Chaquopy's app package directory (the app/ folder, not its parent).",
    )
    args = parser.parse_args()

    root = args.project_root.resolve()
    backend = root / "backend"
    source = backend / "app"
    target_app = (
        args.android_python
        or root / "android" / "app" / "src" / "main" / "python" / "app"
    ).resolve()
    python_root = target_app.parent
    piccolo_config = backend / "piccolo_conf.py"

    if not (source / "main.py").is_file():
        raise SystemExit(f"Backend source not found: {source / 'main.py'}")
    if not piccolo_config.is_file():
        raise SystemExit(f"Piccolo config not found: {piccolo_config}")
    if not (backend / "requirements-android.txt").is_file():
        raise SystemExit("backend/requirements-android.txt is missing")
    if target_app == source.resolve():
        raise SystemExit("Refusing to overwrite the canonical backend source directory.")

    validate_python_source(source)
    python_root.mkdir(parents=True, exist_ok=True)
    copy_python_package(source, target_app)
    shutil.copy2(piccolo_config, python_root / "piccolo_conf.py")

    required = [
        target_app / "android_entry.py",
        target_app / "main.py",
        target_app / "piccolo_app.py",
        python_root / "piccolo_conf.py",
    ]
    missing = [str(path) for path in required if not path.is_file()]
    if missing:
        raise SystemExit("Chaquopy staging is incomplete: " + ", ".join(missing))

    print(f"Staged canonical backend package: {target_app}")
    print(f"Staged Piccolo configuration: {python_root / 'piccolo_conf.py'}")
    print("No database, cache, or bytecode files were copied.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
