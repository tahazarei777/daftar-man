from datetime import date

from app.services.finance import account_status, account_totals, cheque_is_near, remaining_amount


def test_remaining_amount_and_status():
    assert remaining_amount(10_000_000, 3_000_000) == 7_000_000
    assert remaining_amount(10_000_000, 5_000_000) == 5_000_000
    assert account_status(100, 100) == "settled"
    assert account_status(100, 0, cancelled=True) == "cancelled"


def test_dashboard_totals_exclude_cheques_and_cancelled_entries():
    rows = [
        {"kind": "receivable", "amount": 10_000_000, "paidAmount": 5_000_000},
        {"kind": "payable", "amount": 3_000_000, "paidAmount": 1_000_000},
        {"kind": "check", "amount": 8_000_000, "paidAmount": 0},
        {"kind": "receivable", "amount": 2_000_000, "paidAmount": 0, "status": "cancelled"},
    ]
    assert account_totals(rows) == {
        "totalReceivable": 5_000_000,
        "totalPayable": 2_000_000,
        "netBalance": 3_000_000,
    }


def test_cheque_near_includes_overdue_and_next_14_days():
    today = date(2026, 12, 16)
    assert cheque_is_near("2026-12-10", today)
    assert cheque_is_near("2026-12-30", today)
    assert not cheque_is_near("2026-12-31", today)
