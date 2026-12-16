from app.schemas import LocalStorageImport


def test_legacy_migration_accepts_normalized_old_store_with_optional_cheque_fields():
    payload = LocalStorageImport.model_validate({
        "people": [{"id": "p1", "name": "مریم احمدی", "phone": "", "note": "", "avatar": "م"}],
        "records": [
            {"id": "r1", "personId": "p1", "kind": "receivable", "amount": 1000,
             "paidAmount": 200, "date": "2026-12-16", "dueDate": None,
             "description": "قرض", "checkNumber": None, "checkStatus": None, "direction": None,
             "displayStatus": "نمایشی و بدون استفاده"},
            {"id": "r2", "personId": "p1", "kind": "check", "amount": 500,
             "paidAmount": 0, "date": "2026-12-16", "dueDate": "2026-12-20",
             "description": "چک", "checkNumber": "A-1", "checkStatus": "pending", "direction": "issued"},
        ],
    })
    assert payload.people[0].name == "مریم احمدی"
    assert payload.records[0].checkStatus is None
    assert payload.records[1].direction == "issued"
