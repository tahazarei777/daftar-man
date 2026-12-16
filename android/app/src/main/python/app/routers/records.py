from datetime import date

from fastapi import APIRouter, HTTPException, Query

from ..database import DB, TransactionType
from ..responses import success
from ..schemas import PaymentCreate, RecordCreate, RecordUpdate
from ..tables import Cheque, LedgerEntry, Payment, Person
from ..utils.clock import utc_now
from ..services.finance import account_status, remaining_amount
from ..services.serializers import log_activity, payments_total, record_to_dict, records_to_dict

router = APIRouter(prefix="/records", tags=["records"])


async def _get_entry(entry_id: int):
    row = await LedgerEntry.objects().where(LedgerEntry.id == entry_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="مورد پیدا نشد.")
    return row


@router.get("")
async def list_records(person_id: int | None = None, entry_type: str | None = None,
                       status_filter: str | None = Query(default=None, alias="status"),
                       search: str | None = None, include_cancelled: bool = False,
                       limit: int = Query(default=200, ge=1, le=1000),
                       offset: int = Query(default=0, ge=0)):
    query = LedgerEntry.select()
    if person_id is not None:
        query = query.where(LedgerEntry.person == person_id)
    if entry_type in {"receivable", "payable"}:
        query = query.where(LedgerEntry.entry_type == entry_type)
    if not include_cancelled:
        query = query.where(LedgerEntry.is_cancelled == False)
    rows = await query.order_by(LedgerEntry.id, ascending=False)
    records = await records_to_dict(rows)
    if search:
        term = search.strip().lower()
        records = [item for item in records if term in item["personName"].lower()]
    if status_filter:
        records = [item for item in records if item["status"] == status_filter]
    total = len(records)
    return success({"items": records[offset:offset + limit], "total": total, "limit": limit, "offset": offset})


@router.post("", status_code=201)
async def create_record(payload: RecordCreate):
    person = await Person.objects().where((Person.id == payload.personId) & Person.archived_at.is_null()).first()
    if person is None:
        raise HTTPException(status_code=404, detail="شخص انتخاب‌شده پیدا نشد یا بایگانی شده است.")
    now = utc_now()
    async with DB.transaction():
        entry = LedgerEntry(
            person=payload.personId, entry_type=payload.kind, amount=payload.amount,
            entry_date=payload.date, due_date=payload.dueDate,
            description=payload.description or None, created_at=now, updated_at=now,
            is_cancelled=False,
        )
        await entry.save()
        await log_activity(person_id=payload.personId, entity_type="ledger_entry", entity_id=int(entry.id),
                           action="record_created", description=f"ثبت {('طلب' if payload.kind == 'receivable' else 'بدهی')} به مبلغ {payload.amount} تومان")
    row = await LedgerEntry.objects().where(LedgerEntry.id == entry.id).first()
    return success(await record_to_dict(row), "مورد با موفقیت ثبت شد.")


@router.get("/{entry_id}")
async def get_record(entry_id: int):
    return success(await record_to_dict(await _get_entry(entry_id)))


@router.put("/{entry_id}")
@router.patch("/{entry_id}")
async def update_record(entry_id: int, payload: RecordUpdate):
    entry = await _get_entry(entry_id)
    if entry.is_cancelled:
        raise HTTPException(status_code=409, detail="مورد لغوشده قابل ویرایش نیست.")
    changes = payload.model_dump(exclude_unset=True)
    for required_field in ("personId", "kind", "amount", "date"):
        if required_field in changes and changes[required_field] is None:
            raise HTTPException(status_code=422, detail="فیلدهای اصلی حساب نمی‌توانند خالی باشند.")
    if not changes:
        return success(await record_to_dict(entry))
    original_person_id = int(entry.person)
    target_person_id = changes.get("personId", original_person_id)
    person = await Person.objects().where((Person.id == target_person_id) & Person.archived_at.is_null()).first()
    if person is None:
        raise HTTPException(status_code=404, detail="شخص انتخاب‌شده پیدا نشد یا بایگانی شده است.")
    paid = await payments_total(entry_id)
    if "amount" in changes and changes["amount"] < paid:
        raise HTTPException(status_code=409, detail="مبلغ مورد نمی‌تواند کمتر از پرداخت‌های ثبت‌شده باشد.")
    if "personId" in changes:
        entry.person = target_person_id
    if "kind" in changes:
        entry.entry_type = changes["kind"]
    if "amount" in changes:
        entry.amount = changes["amount"]
    if "date" in changes:
        entry.entry_date = changes["date"]
    if "dueDate" in changes:
        entry.due_date = changes["dueDate"]
    if "description" in changes:
        entry.description = changes["description"] or None
    entry.updated_at = utc_now()
    async with DB.transaction():
        await entry.save()
        if target_person_id != original_person_id:
            # Keep every cheque linked to this ledger entry with the same owner.
            await Cheque.update({
                Cheque.person: target_person_id,
                Cheque.updated_at: utc_now(),
            }).where(Cheque.related_entry == entry_id)
        await log_activity(person_id=target_person_id, entity_type="ledger_entry", entity_id=entry_id,
                           action="record_updated", description="ویرایش حساب مالی")
    return success(await record_to_dict(entry), "مورد با موفقیت به‌روزرسانی شد.")


@router.delete("/{entry_id}")
async def cancel_record(entry_id: int):
    entry = await _get_entry(entry_id)
    if not entry.is_cancelled:
        entry.is_cancelled = True
        entry.updated_at = utc_now()
        async with DB.transaction():
            await entry.save()
            await log_activity(person_id=int(entry.person), entity_type="ledger_entry", entity_id=entry_id,
                               action="record_cancelled", description="لغو حساب؛ پرداخت‌ها و تاریخچه حفظ شدند")
    return success({"id": str(entry_id), "status": "cancelled"}, "مورد لغو شد؛ سابقه پرداخت‌ها حفظ شدند.")


@router.get("/{entry_id}/payments")
async def list_payments(entry_id: int):
    await _get_entry(entry_id)
    rows = await Payment.select().where(Payment.ledger_entry == entry_id).order_by(Payment.payment_date)
    return success([{
        "id": str(row["id"]), "amount": int(row["amount"]),
        "date": row["payment_date"].isoformat(), "note": row.get("note") or "",
    } for row in rows])


@router.post("/{entry_id}/payments", status_code=201)
async def add_payment(entry_id: int, payload: PaymentCreate):
    async with DB.transaction(transaction_type=TransactionType.immediate):
        entry = await _get_entry(entry_id)
        if entry.is_cancelled:
            raise HTTPException(status_code=409, detail="برای حساب لغوشده نمی‌توان پرداخت ثبت کرد.")
        paid = await payments_total(entry_id)
        remaining = remaining_amount(int(entry.amount), paid)
        if payload.amount > remaining:
            raise HTTPException(status_code=422, detail=f"مبلغ پرداخت از مانده {remaining} تومان بیشتر است.")
        payment = Payment(
            ledger_entry=entry_id, amount=payload.amount,
            payment_date=payload.paymentDate or date.today(), note=payload.note or None,
            created_at=utc_now(),
        )
        await payment.save()
        await log_activity(person_id=int(entry.person), entity_type="payment", entity_id=int(payment.id),
                           action="payment_created", description=f"ثبت پرداخت {payload.amount} تومان")
    refreshed = await _get_entry(entry_id)
    return success({"paymentId": str(payment.id), "record": await record_to_dict(refreshed)}, "پرداخت با موفقیت ثبت شد.")
