from __future__ import annotations

from datetime import date as Date
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class InputModel(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class PersonCreate(InputModel):
    name: str = Field(min_length=2, max_length=160)
    phone: str | None = Field(default=None, max_length=32)
    note: str | None = Field(default=None, max_length=2000)


class PersonUpdate(InputModel):
    name: str | None = Field(default=None, min_length=2, max_length=160)
    phone: str | None = Field(default=None, max_length=32)
    note: str | None = Field(default=None, max_length=2000)


class RecordCreate(InputModel):
    personId: int = Field(gt=0)
    kind: Literal["receivable", "payable"]
    amount: int = Field(gt=0, le=9_000_000_000_000_000)
    date: Date
    dueDate: Date | None = None
    description: str | None = Field(default=None, max_length=4000)


class RecordUpdate(InputModel):
    personId: int | None = Field(default=None, gt=0)
    kind: Literal["receivable", "payable"] | None = None
    amount: int | None = Field(default=None, gt=0, le=9_000_000_000_000_000)
    date: Date | None = None
    dueDate: Date | None = None
    description: str | None = Field(default=None, max_length=4000)


class PaymentCreate(InputModel):
    amount: int = Field(gt=0, le=9_000_000_000_000_000)
    paymentDate: Date | None = None
    note: str | None = Field(default=None, max_length=2000)


class ChequeCreate(InputModel):
    personId: int = Field(gt=0)
    relatedEntryId: int | None = Field(default=None, gt=0)
    direction: Literal["received", "issued"] = "received"
    amount: int = Field(gt=0, le=9_000_000_000_000_000)
    dueDate: Date
    chequeNumber: str | None = Field(default=None, max_length=64)
    status: Literal["pending", "cashed", "bounced", "cancelled"] = "pending"
    description: str | None = Field(default=None, max_length=4000)


class ChequeUpdate(InputModel):
    personId: int | None = Field(default=None, gt=0)
    relatedEntryId: int | None = Field(default=None, gt=0)
    direction: Literal["received", "issued"] | None = None
    amount: int | None = Field(default=None, gt=0, le=9_000_000_000_000_000)
    dueDate: Date | None = None
    chequeNumber: str | None = Field(default=None, max_length=64)
    status: Literal["pending", "cashed", "bounced", "cancelled"] | None = None
    description: str | None = Field(default=None, max_length=4000)


class ChequeStatusUpdate(InputModel):
    status: Literal["pending", "cashed", "bounced", "cancelled"]


class LegacyPerson(BaseModel):
    # Old localStorage objects may have presentation-only fields. Ignore them
    # deliberately rather than failing a safe, backed-up migration.
    model_config = ConfigDict(extra="ignore", str_strip_whitespace=True)
    id: str
    name: str = Field(min_length=2, max_length=160)
    phone: str | None = None
    note: str | None = None


class LegacyRecord(BaseModel):
    model_config = ConfigDict(extra="ignore", str_strip_whitespace=True)
    id: str
    personId: str
    kind: Literal["receivable", "payable", "check"]
    amount: int = Field(gt=0)
    paidAmount: int = Field(default=0, ge=0)
    date: Date | None = None
    dueDate: Date | None = None
    description: str | None = None
    checkNumber: str | None = None
    direction: Literal["received", "issued"] | None = None
    checkStatus: Literal["pending", "paid", "returned", "cancelled", "cashed", "bounced"] | None = None


class LocalStorageImport(InputModel):
    people: list[LegacyPerson] = Field(default_factory=list, max_length=10000)
    records: list[LegacyRecord] = Field(default_factory=list, max_length=50000)


class HealthResponse(BaseModel):
    status: Literal["ok"]
    database: Literal["ready"]
    app: str
    version: str
