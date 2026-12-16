from piccolo.columns import BigInt, Boolean, Date, ForeignKey, Integer, Serial, Text, Timestamp, Varchar
from piccolo.table import Table

from .database import DB


class Person(Table):
    full_name = Varchar(length=160)
    phone = Varchar(length=32, null=True)
    notes = Text(null=True)
    created_at = Timestamp()
    updated_at = Timestamp()
    archived_at = Timestamp(null=True, default=None)
    class Meta:
        db = DB
        tablename = "people"


class LedgerEntry(Table):
    person = ForeignKey(references=Person)
    entry_type = Varchar(length=16)  # receivable | payable
    amount = BigInt()
    entry_date = Date()
    due_date = Date(null=True)
    description = Text(null=True)
    created_at = Timestamp()
    updated_at = Timestamp()
    is_cancelled = Boolean(default=False)

    class Meta:
        db = DB
        tablename = "ledger_entries"


class Payment(Table):
    ledger_entry = ForeignKey(references=LedgerEntry)
    amount = BigInt()
    payment_date = Date()
    note = Text(null=True)
    created_at = Timestamp()

    class Meta:
        db = DB
        tablename = "payments"


class Cheque(Table):
    person = ForeignKey(references=Person)
    related_entry = ForeignKey(references=LedgerEntry, null=True)
    cheque_number = Varchar(length=64, null=True)
    direction = Varchar(length=16)  # received | issued
    amount = BigInt()
    due_date = Date()
    status = Varchar(length=16, default="pending")  # pending | cashed | bounced | cancelled
    description = Text(null=True)
    created_at = Timestamp()
    updated_at = Timestamp()

    class Meta:
        db = DB
        tablename = "cheques"


class ActivityLog(Table):
    person = ForeignKey(references=Person, null=True)
    entity_type = Varchar(length=24)
    entity_id = Integer()
    action = Varchar(length=40)
    description = Text()
    occurred_at = Timestamp()

    class Meta:
        db = DB
        tablename = "activity_logs"

