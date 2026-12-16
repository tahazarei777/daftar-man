from datetime import datetime

from fastapi import APIRouter, HTTPException, Query

from ..database import DB
from ..responses import success
from ..schemas import PersonCreate, PersonUpdate
from ..tables import Cheque, LedgerEntry, Person
from ..utils.clock import utc_now
from ..services.serializers import log_activity, person_to_dict

router = APIRouter(prefix="/people", tags=["people"])


@router.get("")
async def list_people(search: str | None = None, include_archived: bool = False,
                      limit: int = Query(default=100, ge=1, le=500),
                      offset: int = Query(default=0, ge=0)):
    query = Person.select()
    if not include_archived:
        query = query.where(Person.archived_at.is_null())
    if search:
        term = search.strip().lower()
        rows = await query.order_by(Person.id, ascending=False)
        filtered = [row for row in rows if term in (row["full_name"] or "").lower() or term in (row.get("phone") or "").lower()]
        filtered = filtered[offset:offset + limit]
    else:
        filtered = await query.order_by(Person.id, ascending=False).limit(limit).offset(offset)
    return success([await person_to_dict(row, include_summary=True) for row in filtered])


@router.post("", status_code=201)
async def create_person(payload: PersonCreate):
    now = utc_now()
    async with DB.transaction():
        person = Person(full_name=payload.name, phone=payload.phone or None,
                        notes=payload.note or None, created_at=now, updated_at=now,
                        archived_at=None)
        await person.save()
        await log_activity(person_id=int(person.id), entity_type="person", entity_id=int(person.id),
                           action="person_created", description=f"Ø§ÙØ²ÙˆØ¯Ù† Ø´Ø®Øµ {payload.name}")
    row = await Person.objects().where(Person.id == person.id).first()
    return success(await person_to_dict(row), "Ø´Ø®Øµ Ø¨Ø§ Ù…ÙˆÙÙ‚ÛŒØª Ø«Ø¨Øª Ø´Ø¯.")


@router.get("/{person_id}")
async def get_person(person_id: int):
    row = await Person.objects().where(Person.id == person_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Ø´Ø®Øµ Ù¾ÛŒØ¯Ø§ Ù†Ø´Ø¯.")
    return success(await person_to_dict(row, include_summary=True))


@router.get("/{person_id}/summary")
async def get_person_summary(person_id: int):
    row = await Person.objects().where(Person.id == person_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Ø´Ø®Øµ Ù¾ÛŒØ¯Ø§ Ù†Ø´Ø¯.")
    entries = await LedgerEntry.select().where(LedgerEntry.person == person_id)
    from ..services.serializers import record_to_dict
    records = [await record_to_dict(item) for item in entries]
    receivable = sum(item["remainingAmount"] for item in records if item["kind"] == "receivable" and not item["isCancelled"])
    payable = sum(item["remainingAmount"] for item in records if item["kind"] == "payable" and not item["isCancelled"])
    return success({
        "person": await person_to_dict(row),
        "totalReceivable": receivable,
        "totalPayable": payable,
        "netBalance": receivable - payable,
        "recordCount": len(records),
        "chequeCount": await Cheque.count().where(Cheque.person == person_id),
    })


@router.put("/{person_id}")
@router.patch("/{person_id}")
async def update_person(person_id: int, payload: PersonUpdate):
    row = await Person.objects().where(Person.id == person_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Ø´Ø®Øµ Ù¾ÛŒØ¯Ø§ Ù†Ø´Ø¯.")
    changes = payload.model_dump(exclude_unset=True)
    if "name" in changes:
        if not changes["name"]:
            raise HTTPException(status_code=422, detail="Ù†Ø§Ù… Ø´Ø®Øµ Ù†Ù…ÛŒâ€ŒØªÙˆØ§Ù†Ø¯ Ø®Ø§Ù„ÛŒ Ø¨Ø§Ø´Ø¯.")
        row.full_name = changes["name"]
    if "phone" in changes:
        row.phone = changes["phone"] or None
    if "note" in changes:
        row.notes = changes["note"] or None
    row.updated_at = utc_now()
    async with DB.transaction():
        await row.save()
        await log_activity(person_id=person_id, entity_type="person", entity_id=person_id,
                           action="person_updated", description="ÙˆÛŒØ±Ø§ÛŒØ´ Ø§Ø·Ù„Ø§Ø¹Ø§Øª Ø´Ø®Øµ")
    return success(await person_to_dict(row), "Ø§Ø·Ù„Ø§Ø¹Ø§Øª Ø´Ø®Øµ Ø¨Ù‡â€ŒØ±ÙˆØ²Ø±Ø³Ø§Ù†ÛŒ Ø´Ø¯.")


@router.delete("/{person_id}")
async def archive_person(person_id: int):
    row = await Person.objects().where(Person.id == person_id).first()
    if row is None:
        raise HTTPException(status_code=404, detail="Ø´Ø®Øµ Ù¾ÛŒØ¯Ø§ Ù†Ø´Ø¯.")
    if row.archived_at is None:
        row.archived_at = utc_now()
        row.updated_at = utc_now()
        async with DB.transaction():
            await row.save()
            await log_activity(person_id=person_id, entity_type="person", entity_id=person_id,
                               action="person_archived", description="Ø¨Ø§ÛŒÚ¯Ø§Ù†ÛŒ Ø´Ø®ØµØ› Ø³ÙˆØ§Ø¨Ù‚ Ù…Ø§Ù„ÛŒ Ø­ÙØ¸ Ø´Ø¯Ù†Ø¯")
    return success({"id": str(person_id), "archived": True}, "Ø´Ø®Øµ Ø¨Ø§ÛŒÚ¯Ø§Ù†ÛŒ Ø´Ø¯Ø› Ø³ÙˆØ§Ø¨Ù‚ Ù…Ø§Ù„ÛŒ Ø­ÙØ¸ Ø´Ø¯Ù†Ø¯.")

