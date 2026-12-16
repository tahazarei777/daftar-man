from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.backup import create_backup, restore_backup  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Create or restore a validated DaftarMan SQLite backup.")
    parser.add_argument("action", choices=["backup", "restore"])
    parser.add_argument("--database", type=Path, required=True)
    parser.add_argument("--file", type=Path, required=True)
    args = parser.parse_args()

    if args.action == "backup":
        create_backup(args.database, args.file)
        print(f"Backup created and validated: {args.file}")
    else:
        safety = restore_backup(args.file, args.database)
        print(f"Backup restored and validated: {args.database}")
        if safety:
            print(f"Pre-restore database kept at: {safety}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
