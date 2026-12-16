from datetime import date, timedelta

from fastapi import APIRouter

from ..responses import success
from ..tables import ActivityLog, Cheque, LedgerEntry, Person
from ..services.finance import remaining_amount
from ..services.serializers import activity_to_dict, cheque_to_dict, payments_total

router = APIRouter(prefix="/dashboard", tags=["dashboard"])


@router.get("")
async def dashboard():
    entries = await LedgerEntry.select().where(LedgerEntry.is_cancelled == False)
    total_receivable = total_payable = 0
    for entry in entries:
        remaining = remaining_amount(int(entry["amount"]), await payments_total(int(entry["id"])))
        if entry["entry_type"] == "receivable":
            total_receivable += remaining
        else:
            total_payable += remaining

    today = date.today()
    through = today + timedelta(days=14)
    cheque_rows = await Cheque.select().where(Cheque.status == "pending").order_by(Cheque.due_date)
    near_cheques = []
    for row in cheque_rows:
        due = row["due_date"]
        if due <= through:
            near_cheques.append(await cheque_to_dict(row))
        if len(near_cheques) == 3:
            break

    activity_rows = await ActivityLog.select().order_by(ActivityLog.occurred_at, ascending=False).limit(6)
    activities = [await activity_to_dict(row) for row in activity_rows]
    data = {
        "total_receivable": total_receivable,
        "total_payable": total_payable,
        "net_balance": total_receivable - total_payable,
        "upcoming_cheques": near_cheques,
        "recent_activities": activities,
        # camelCase aliases keep the existing Vue presentation stable.
        "totalReceivable": total_receivable,
        "totalPayable": total_payable,
        "netBalance": total_receivable - total_payable,
        "nearChecks": near_cheques,
        "latestActivities": activities,
        "peopleCount": await Person.count().where(Person.archived_at.is_null()),
        "recordCount": len(entries),
        "asOf": today.isoformat(),
    }
    return success(data)
