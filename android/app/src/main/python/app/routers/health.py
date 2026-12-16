from fastapi import APIRouter, HTTPException, Request

from ..config import APP_NAME, APP_VERSION
from ..responses import success
from ..schemas import HealthResponse
from ..tables import Person

router = APIRouter(tags=["health"])


@router.get("/health")
async def health(request: Request):
    if not getattr(request.app.state, "db_ready", False):
        raise HTTPException(status_code=503, detail="پایگاه داده هنوز آماده نیست.")
    await Person.count()
    return success({"status": "ok", "database": "ready", "app": APP_NAME, "version": APP_VERSION}, "ارتباط با دفتر من برقرار است.")
