import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel, Field

from app.modules.transactions.models import TransactionSource, TransactionType


class CreateTransactionRequest(BaseModel):
    type: TransactionType
    amount: Decimal = Field(gt=0)
    account_id: uuid.UUID
    category_id: uuid.UUID
    payment_method_id: uuid.UUID | None = None
    description: str | None = Field(default=None, max_length=255)
    notes: str | None = None
    transaction_date: date
    source: TransactionSource = TransactionSource.manual


class UpdateTransactionRequest(BaseModel):
    amount: Decimal | None = Field(default=None, gt=0)
    account_id: uuid.UUID | None = None
    category_id: uuid.UUID | None = None
    payment_method_id: uuid.UUID | None = None
    description: str | None = Field(default=None, max_length=255)
    notes: str | None = None
    transaction_date: date | None = None


class TransactionOut(BaseModel):
    id: uuid.UUID
    type: TransactionType
    amount: Decimal
    account_id: uuid.UUID
    category_id: uuid.UUID
    payment_method_id: uuid.UUID | None
    description: str | None
    notes: str | None
    transaction_date: date
    source: TransactionSource

    model_config = {"from_attributes": True}


class TransactionListResponse(BaseModel):
    items: list[TransactionOut]
    total: int
    page: int
    page_size: int
