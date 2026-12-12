import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel, Field, model_validator


class CreateTransferRequest(BaseModel):
    from_account_id: uuid.UUID
    to_account_id: uuid.UUID
    amount: Decimal = Field(gt=0)
    description: str | None = Field(default=None, max_length=255)
    transfer_date: date

    @model_validator(mode="after")
    def accounts_must_differ(self) -> "CreateTransferRequest":
        if self.from_account_id == self.to_account_id:
            raise ValueError("from_account_id and to_account_id must be different")
        return self


class TransferOut(BaseModel):
    id: uuid.UUID
    from_account_id: uuid.UUID
    to_account_id: uuid.UUID
    amount: Decimal
    description: str | None
    transfer_date: date

    model_config = {"from_attributes": True}
