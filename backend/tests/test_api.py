"""Integration tests use a disposable SQLite database, never the user's database."""
from __future__ import annotations

import os
import tempfile
from pathlib import Path

TEST_DIR = Path(tempfile.mkdtemp(prefix="daftar-tests-"))
os.environ["DAFTAR_DATABASE_PATH"] = str(TEST_DIR / "test.sqlite3")

from fastapi.testclient import TestClient  # noqa: E402
from app.main import app  # noqa: E402


def data(response):
    body = response.json()
    assert body["success"] is True, body
    return body["data"]


def test_people_records_payments_cheques_dashboard_and_history():
    with TestClient(app) as client:
        assert data(client.get("/api/v1/health"))["database"] == "ready"
        person = data(client.post("/api/v1/people", json={"name": "آزمون کاربر", "phone": "09120000000"}))
        person_id = int(person["id"])

        record = data(client.post("/api/v1/records", json={
            "personId": person_id, "kind": "receivable", "amount": 10_000_000,
            "date": "2026-12-16", "dueDate": "2026-12-30", "description": "تست مالی",
        }))
        entry_id = int(record["id"])
        assert record["remainingAmount"] == 10_000_000

        first = data(client.post(f"/api/v1/records/{entry_id}/payments", json={
            "amount": 3_000_000, "paymentDate": "2026-12-16", "note": "اول"
        }))
        assert first["record"]["remainingAmount"] == 7_000_000
        second = data(client.post(f"/api/v1/records/{entry_id}/payments", json={
            "amount": 2_000_000, "paymentDate": "2026-12-17", "note": "دوم"
        }))
        assert second["record"]["remainingAmount"] == 5_000_000
        rejected = client.post(f"/api/v1/records/{entry_id}/payments", json={"amount": 5_000_001})
        assert rejected.status_code == 422

        cheque = data(client.post("/api/v1/cheques", json={
            "personId": person_id, "direction": "received", "amount": 8_000_000,
            "dueDate": "2026-12-20", "chequeNumber": "A-100",
        }))
        assert cheque["kind"] == "check"
        assert client.patch(f"/api/v1/cheques/{cheque['id']}/status", json={"status": "cashed"}).status_code == 200

        dashboard = data(client.get("/api/v1/dashboard"))
        assert dashboard["total_receivable"] == 5_000_000
        assert dashboard["total_payable"] == 0
        assert dashboard["net_balance"] == 5_000_000
        assert client.get("/api/v1/activities", params={"person_id": person_id}).status_code == 200
        assert client.get("/api/v1/people", params={"search": "آزمون"}).status_code == 200

        # Moving a ledger entry also moves every cheque linked to that entry.
        other_person = data(client.post("/api/v1/people", json={"name": "آزمون کاربر دوم"}))
        other_person_id = int(other_person["id"])
        linked_cheque = data(client.post("/api/v1/cheques", json={
            "personId": person_id, "relatedEntryId": entry_id,
            "direction": "received", "amount": 1_000_000, "dueDate": "2026-12-31",
        }))
        moved_record = data(client.patch(f"/api/v1/records/{entry_id}", json={"personId": other_person_id}))
        assert moved_record["personId"] == str(other_person_id)
        moved_cheque = data(client.get(f"/api/v1/cheques/{linked_cheque['id']}"))
        assert moved_cheque["personId"] == str(other_person_id)

        # The list endpoint uses the batched serializer and still returns payment totals.
        record_page = data(client.get("/api/v1/records"))
        listed = next(item for item in record_page["items"] if item["id"] == str(entry_id))
        assert listed["personName"] == "آزمون کاربر دوم"
        assert listed["paidAmount"] == 5_000_000

        # Archive preserves financial rows and person references.
        assert client.delete(f"/api/v1/people/{person_id}").status_code == 200
        assert data(client.get(f"/api/v1/records/{entry_id}"))["personName"] == "آزمون کاربر دوم"
