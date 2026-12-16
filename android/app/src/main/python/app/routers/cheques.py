from datetime import date

from fastapi import APIRouter, HTTPException, Query

from ..database import DB
from ..responses import success
from ..schemas import ChequeCreate, ChequeStatusUpdate, ChequeUpdate
from ..tables import Cheque, LedgerEntry, Person
from ..utils.clock import utc_now
from ..services.serializers import cheque_to_dict, log_activity

router = APIRouter(prefix="/cheques", tags=["cheques"])


async def _get_cheque(cheque_id: int):
    row = await Cheque.objects().where(Cheque.id == cheque_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="چک پیدا نشد.")
    return row


@router.get("")
async def list_cheques(person_id: int | None = None, status_filter: str | None = Query(default=None, alias="status"),
                       direction: str | None = None, due_from: date | None = None, due_to: date | None = None,
                       limit: int = Query(default=500, ge=1, le=1000), offset: int = Query(default=0, ge=0)):
    query = Cheque.select()
    if person_id is not None:
        query = query.where(Cheque.person == person_id)
    if status_filter:
        query = query.where(Cheque.status == status_filter)
    if direction in {"received", "issued"}:
        query = query.where(Cheque.direction == direction)
    if due_from is not None:
        query = query.where(Cheque.due_date >= due_from)
    if due_to is not None:
        query = query.where(Cheque.due_date <= due_to)
    rows = await query.order_by(Cheque.due_date).limit(limit).offset(offset)
    result = [await cheque_to_dict(row) for row in rows]
    return success(result)


@router.post("", status_code=201)
async def create_cheque(payload: ChequeCreate):
    person = await Person.objects().where((Person.id == payload.personId) & Person.archived_at.is_null()).first()
    if person is None:
        raise HTTPException(status_code=404, detail="شخص انتخاب‌شده پیدا نشد یا بایگانی شده است.")
    if payload.relatedEntryId is not None:
        related = await LedgerEntry.objects().where(LedgerEntry.id == payload.relatedEntryId).first()
        if related is None or int(related.person) != payload.personId:
            raise HTTPException(status_code=422, detail="حساب مرتبط معتبر نیست یا متعلق به این شخص نیست.")
    now = utc_now()
    async with DB.transaction():
        cheque = Cheque(
            person=payload.personId, related_entry=payload.relatedEntryId,
            cheque_number=payload.chequeNumber or None, direction=payload.direction,
            amount=payload.amount, due_date=payload.dueDate, status=payload.status,
            description=payload.description or None, created_at=now, updated_at=now,
        )
        await cheque.save()
        await log_activity(person_id=payload.personId, entity_type="cheque", entity_id=int(cheque.id),
                           action="cheque_created", description=f"ثبت چک به مبلغ {payload.amount} تومان")
    return success(await cheque_to_dict(cheque), "چک با موفقیت ثبت شد.")


@router.get("/{cheque_id}")
async def get_cheque(cheque_id: int):
    return success(await cheque_to_dict(await _get_cheque(cheque_id)))


@router.put("/{cheque_id}")
@router.patch("/{cheque_id}")
async def update_cheque(cheque_id: int, payload: ChequeUpdate):
    cheque = await _get_cheque(cheque_id)
    changes = payload.model_dump(exclude_unset=True)
    for required_field in ("personId", "direction", "amount", "dueDate", "status"):
        if required_field in changes and changes[required_field] is None:
            raise HTTPException(status_code=422, detail="فیلدهای اصلی چک نمی‌توانند خالی باشند.")
    if not changes:
        return success(await cheque_to_dict(cheque))
    person_id = changes.get("personId", int(cheque.person))
    person = await Person.objects().where((Person.id == person_id) & Person.archived_at.is_null()).first()
    if person is None:
        raise HTTPException(status_code=404, detail="شخص انتخاب‌شده پیدا نشد یا بایگانی شده است.")
    related_id = changes.get("relatedEntryId", int(cheque.related_entry) if cheque.related_entry else None)
    if related_id is not None:
        related = await LedgerEntry.objects().where(LedgerEntry.id == related_id).first()
        if related is None or int(related.person) != person_id:
            raise HTTPException(status_code=422, detail="حساب مرتبط معتبر نیست یا متعلق به این شخص نیست.")
    for key, column in (("personId", "person"), ("relatedEntryId", "related_entry"),
                        ("direction", "direction"), ("amount", "amount"), ("dueDate", "due_date"),
                        ("chequeNumber", "cheque_number"), ("status", "status"), ("description", "description")):
        if key in changes:
            value = changes[key]
            setattr(cheque, column, value or None if key in {"relatedEntryId", "chequeNumber", "description"} else value)
    cheque.updated_at = utc_now()
    async with DB.transaction():
        await cheque.save()
        await log_activity(person_id=person_id, entity_type="cheque", entity_id=cheque_id,
                           action="cheque_updated", description="ویرایش اطلاعات چک")
    return success(await cheque_to_dict(cheque), "اطلاعات چک به‌روزرسانی شد.")


@router.patch("/{cheque_id}/status")
async def update_cheque_status(cheque_id: int, payload: ChequeStatusUpdate):
    cheque = await _get_cheque(cheque_id)
    cheque.status = payload.status
    cheque.updated_at = utc_now()
    async with DB.transaction():
        await cheque.save()
        await log_activity(person_id=int(cheque.person), entity_type="cheque", entity_id=cheque_id,
                           action="cheque_status_changed", description=f"تغییر وضعیت چک به {payload.status}")
    return success(await cheque_to_dict(cheque), "وضعیت چک به‌روزرسانی شد.")


@router.delete("/{cheque_id}")
async def cancel_cheque(cheque_id: int):
    cheque = await _get_cheque(cheque_id)
    cheque.status = "cancelled"
    cheque.updated_at = utc_now()
    async with DB.transaction():
        await cheque.save()
        await log_activity(person_id=int(cheque.person), entity_type="cheque", entity_id=cheque_id,
                           action="cheque_status_changed", description="لغو چک؛ سوابق حفظ شدند")
    return success(await cheque_to_dict(cheque), "چک لغو شد؛ سابقه آن حفظ شد.")
