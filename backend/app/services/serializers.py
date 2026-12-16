from __future__ import annotations

from datetime import date, datetime, timezone
from typing import Any

from ..tables import ActivityLog, Cheque, LedgerEntry, Payment, Person
from ..utils.clock import utc_now
from .finance import account_status, remaining_amount


def _get(row: Any, key: str, default: Any = None) -> Any:
    if isinstance(row, dict):
        return row.get(key, default)
    return getattr(row, key, default)


def _iso(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    return str(value)


def _dict(row: Any) -> dict[str, Any]:
    if isinstance(row, dict):
        return row
    to_dict = getattr(row, "to_dict", None)
    return to_dict() if callable(to_dict) else vars(row)


async def payments_total(entry_id: int) -> int:
    rows = await Payment.select(Payment.amount).where(Payment.ledger_entry == entry_id)
    return sum(int(item["amount"]) for item in rows)


async def record_to_dict(row: Any) -> dict[str, Any]:
    data = _dict(row)
    entry_id = int(data["id"])
    person_id = int(data["person"])
    person = await Person.objects().where(Person.id == person_id).first()
    paid = await payments_total(entry_id)
    amount = int(data["amount"])
    cancelled = bool(data.get("is_cancelled", False))
    return {
        "id": str(entry_id),
        "personId": str(person_id),
        "personName": person.full_name if person else "",
        "kind": data["entry_type"],
        "amount": amount,
        "paidAmount": paid,
        "remainingAmount": remaining_amount(amount, paid),
        "date": _iso(data["entry_date"]),
        "dueDate": _iso(data.get("due_date")) or "",
        "description": data.get("description") or "",
        "status": account_status(amount, paid, cancelled),
        "isCancelled": cancelled,
    }


async def person_to_dict(row: Any, include_summary: bool = False) -> dict[str, Any]:
    data = _dict(row)
    result = {
        "id": str(data["id"]),
        "name": data["full_name"],
        "phone": data.get("phone") or "",
        "note": data.get("notes") or "",
        "archived": data.get("archived_at") is not None,
    }
    if include_summary:
        entries = await LedgerEntry.select().where(
            (LedgerEntry.person == int(data["id"])) & (LedgerEntry.is_cancelled == False)
        )
        receivable = payable = 0
        for entry in entries:
            paid = await payments_total(int(entry["id"]))
            remaining = remaining_amount(int(entry["amount"]), paid)
            if entry["entry_type"] == "receivable":
                receivable += remaining
            else:
                payable += remaining
        result.update({
            "totalReceivable": receivable,
            "totalPayable": payable,
            "netBalance": receivable - payable,
        })
    return result


async def cheque_to_dict(row: Any) -> dict[str, Any]:
    data = _dict(row)
    cheque_id = int(data["id"])
    person_id = int(data["person"])
    person = await Person.objects().where(Person.id == person_id).first()
    related = data.get("related_entry")
    return {
        "id": str(cheque_id),
        "recordId": str(related) if related else "",
        "personId": str(person_id),
        "personName": person.full_name if person else "",
        "kind": "check",
        "direction": data["direction"],
        "amount": int(data["amount"]),
        "paidAmount": 0,
        "remainingAmount": int(data["amount"]),
        "date": _iso(data["created_at"])[:10],
        "dueDate": _iso(data["due_date"]),
        "checkNumber": data.get("cheque_number") or "",
        "checkStatus": data["status"],
        "status": data["status"],
        "description": data.get("description") or "",
    }


async def activity_to_dict(row: Any) -> dict[str, Any]:
    data = _dict(row)
    person_id = data.get("person")
    person = await Person.objects().where(Person.id == int(person_id)).first() if person_id else None
    return {
        "id": str(data["id"]),
        "personId": str(person_id) if person_id else "",
        "personName": person.full_name if person else "",
        "entityType": data["entity_type"],
        "entityId": int(data["entity_id"]),
        "action": data["action"],
        "description": data["description"],
        "date": _iso(data["occurred_at"]),
    }


async def log_activity(
    *, person_id: int | None, entity_type: str, entity_id: int,
    action: str, description: str,
) -> None:
    await ActivityLog(
        person=person_id,
        entity_type=entity_type,
        entity_id=entity_id,
        action=action,
        description=description,
        occurred_at=utc_now(),
    ).save()
