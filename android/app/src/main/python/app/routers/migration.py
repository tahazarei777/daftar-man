from datetime import date

from fastapi import APIRouter, HTTPException

from ..database import DB, TransactionType
from ..responses import success
from ..schemas import LocalStorageImport
from ..tables import Cheque, LedgerEntry, Payment, Person
from ..utils.clock import utc_now
from ..services.serializers import log_activity

router = APIRouter(prefix="/migration", tags=["migration"])


@router.post("/local-storage")
async def import_legacy_local_storage(payload: LocalStorageImport):
    # All-or-nothing migration. It only runs against a completely empty database,
    # so retries cannot duplicate a partially migrated account book.
    mapping: dict[str, int] = {}
    imported_records = imported_cheques = imported_payments = 0
    now = utc_now()
    async with DB.transaction(transaction_type=TransactionType.immediate):
        if await Person.count() or await LedgerEntry.count() or await Cheque.count():
            raise HTTPException(status_code=409, detail="دفتر SQLite از قبل اطلاعات دارد؛ انتقال خودکار برای جلوگیری از اطلاعات تکراری انجام نشد.")
        for old in payload.people:
            person = Person(full_name=old.name.strip(), phone=old.phone or None, notes=old.note or None,
                            created_at=now, updated_at=now)
            await person.save()
            mapping[old.id] = int(person.id)
            await log_activity(person_id=int(person.id), entity_type="person", entity_id=int(person.id),
                               action="person_created", description="انتقال شخص از نسخه قبلی برنامه")
        for old in payload.records:
            person_id = mapping.get(old.personId)
            if person_id is None:
                raise HTTPException(status_code=422, detail="یکی از سوابق به شخصی متصل است که در نسخه قبلی پیدا نشد.")
            entry_date = old.date or date.today()
            if old.kind == "check":
                status = {"paid": "cashed", "returned": "bounced"}.get(old.checkStatus or "pending", old.checkStatus or "pending")
                cheque = Cheque(person=person_id, related_entry=None, cheque_number=old.checkNumber or None,
                                direction=old.direction or "received", amount=old.amount, due_date=old.dueDate or entry_date,
                                status=status, description=old.description or None, created_at=now, updated_at=now)
                await cheque.save()
                imported_cheques += 1
                await log_activity(person_id=person_id, entity_type="cheque", entity_id=int(cheque.id),
                                   action="cheque_created", description="انتقال چک از نسخه قبلی برنامه")
                continue
            entry = LedgerEntry(person=person_id, entry_type=old.kind, amount=old.amount,
                                entry_date=entry_date, due_date=old.dueDate,
                                description=old.description or None, created_at=now, updated_at=now,
                                is_cancelled=False)
            await entry.save()
            imported_records += 1
            paid = min(int(old.paidAmount), int(old.amount))
            if paid:
                payment = Payment(ledger_entry=int(entry.id), amount=paid, payment_date=entry_date,
                                  note="انتقال پرداخت‌های تجمیعی از نسخه قبلی", created_at=now)
                await payment.save()
                imported_payments += 1
            await log_activity(person_id=person_id, entity_type="ledger_entry", entity_id=int(entry.id),
                               action="record_created", description="انتقال سابقه مالی از نسخه قبلی برنامه")
    return success({
        "people": len(mapping), "records": imported_records,
        "cheques": imported_cheques, "payments": imported_payments,
    }, "اطلاعات نسخه قبلی با موفقیت به SQLite منتقل شد.")
