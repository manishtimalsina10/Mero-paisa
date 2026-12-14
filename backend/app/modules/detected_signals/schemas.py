import uuid
from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel

from app.modules.detected_signals.models import SignalDirection, SignalSource, SignalStatus


class IngestSignalRequest(BaseModel):
    source: SignalSource
    sender_identifier: str
    raw_text: str
    detected_at: datetime


class DetectedSignalOut(BaseModel):
    id: uuid.UUID
    source: SignalSource
    sender_identifier: str
    raw_text: str
    detected_at: datetime
    parsed_amount: Decimal | None
    parsed_direction: SignalDirection | None
    parsed_account_hint: str | None
    status: SignalStatus
    paired_signal_id: uuid.UUID | None

    model_config = {"from_attributes": True}


class ConfirmAsTransactionRequest(BaseModel):
    account_id: uuid.UUID
    category_id: uuid.UUID
    description: str | None = None


class ConfirmAsTransferRequest(BaseModel):
    from_account_id: uuid.UUID
    to_account_id: uuid.UUID
    description: str | None = None
