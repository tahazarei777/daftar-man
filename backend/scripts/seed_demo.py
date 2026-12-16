from __future__ import annotations

import asyncio
import os
import sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.database import DB, initialise_database  # noqa: E402
from app.tables import Cheque, LedgerEntry, Payment, Person  # noqa: E402
from app.utils.clock import utc_now  # noqa: E402

DEMO_PEOPLE = [
    ("علی رضایی", "09120000001"), ("مریم احمدی", "09120000002"),
    ("حسین کریمی", "09120000003"), ("زهرا محمدی", "09120000004"),
    ("رضا جعفری", "09120000005"),
]


async def main() -> None:
    if os.getenv("SEED_DEMO_DATA") != "1":
        raise SystemExit("Seed disabled. Set SEED_DEMO_DATA=1 to explicitly create demo rows.")
    await initialise_database()
    existing = await Person.select().where(Person.notes == "[DEMO]")
    if existing:
        print("Demo seed already exists; no duplicate data added.")
        return
    now = utc_now()
    person_ids: list[int] = []
    async with DB.transaction():
        for name, phone in DEMO_PEOPLE:
            person = Person(full_name=name, phone=phone, notes="[DEMO] داده آزمایشی", created_at=now, updated_at=now)
            await person.save()
            person_ids.append(int(person.id))
        for i in range(5):
            entry = LedgerEntry(person=person_ids[i], entry_type="receivable", amount=(i + 1) * 1_000_000,
                                entry_date=date.today() - timedelta(days=i), due_date=date.today() + timedelta(days=4 + i),
                                description="طلب آزمایشی", created_at=now, updated_at=now, is_cancelled=False)
            await entry.save()
            if i == 0:
                await Payment(ledger_entry=int(entry.id), amount=250_000, payment_date=date.today(),
                              note="پرداخت آزمایشی", created_at=now).save()
        for i in range(3):
            entry = LedgerEntry(person=person_ids[i + 2], entry_type="payable", amount=(i + 1) * 750_000,
                                entry_date=date.today() - timedelta(days=2), due_date=None,
                                description="بدهی آزمایشی", created_at=now, updated_at=now, is_cancelled=False)
            await entry.save()
        for i in range(3):
            cheque = Cheque(person=person_ids[i], related_entry=None, cheque_number=f"DM-{100+i}",
                            direction="received" if i < 2 else "issued", amount=(i + 1) * 500_000,
                            due_date=date.today() + timedelta(days=3 + i * 5), status="pending",
                            description="چک آزمایشی", created_at=now, updated_at=now)
            await cheque.save()
    print("Created 5 people, 5 receivables, 3 payables and 3 cheques.")


if __name__ == "__main__":
    asyncio.run(main())
