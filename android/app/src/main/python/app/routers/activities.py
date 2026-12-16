from datetime import date

from fastapi import APIRouter, Query

from ..responses import success
from ..tables import ActivityLog
from ..services.serializers import activity_to_dict

router = APIRouter(prefix="/activities", tags=["activities"])


@router.get("")
async def list_activities(person_id: int | None = None, action: str | None = None,
                         date_from: date | None = None, date_to: date | None = None,
                         limit: int = Query(default=100, ge=1, le=500),
                         offset: int = Query(default=0, ge=0)):
    query = ActivityLog.select()
    if person_id is not None:
        query = query.where(ActivityLog.person == person_id)
    if action:
        query = query.where(ActivityLog.action == action)
    rows = await query.order_by(ActivityLog.occurred_at, ascending=False)
    result = [await activity_to_dict(row) for row in rows]
    if date_from:
        result = [item for item in result if item["date"][:10] >= date_from.isoformat()]
    if date_to:
        result = [item for item in result if item["date"][:10] <= date_to.isoformat()]
    return success({"items": result[offset:offset + limit], "total": len(result), "limit": limit, "offset": offset})
