from __future__ import annotations

from typing import Any


def success(data: Any = None, message: str = "عملیات با موفقیت انجام شد.") -> dict[str, Any]:
    return {"success": True, "message": message, "data": data}


def failure(message: str, errors: Any = None) -> dict[str, Any]:
    return {"success": False, "message": message, "errors": errors or {}}
