from __future__ import annotations

from datetime import date, timedelta
from typing import Any


def remaining_amount(amount: int, paid: int) -> int:
    return max(0, int(amount) - int(paid))


def account_totals(entries: list[dict[str, Any]]) -> dict[str, int]:
    receivable = payable = 0
    for item in entries:
        if item.get("status") == "cancelled" or item.get("isCancelled"):
            continue
        remaining = remaining_amount(item["amount"], item.get("paidAmount", 0))
        if item["kind"] == "receivable":
            receivable += remaining
        elif item["kind"] == "payable":
            payable += remaining
    return {
        "totalReceivable": receivable,
        "totalPayable": payable,
        "netBalance": receivable - payable,
    }


def account_status(amount: int, paid: int, cancelled: bool = False) -> str:
    if cancelled:
        return "cancelled"
    return "settled" if remaining_amount(amount, paid) == 0 else "open"


def cheque_is_near(due_date: str | date, today: date | None = None, days: int = 14) -> bool:
    today = today or date.today()
    try:
        due = due_date if isinstance(due_date, date) else date.fromisoformat(str(due_date))
    except (TypeError, ValueError):
        return False
    return due <= today + timedelta(days=days)
