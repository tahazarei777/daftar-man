from __future__ import annotations

import asyncio
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.database import initialise_database  # noqa: E402


async def main() -> None:
    await initialise_database()
    print("Piccolo schema checked: five domain tables are present (create-if-missing).")


if __name__ == "__main__":
    asyncio.run(main())
