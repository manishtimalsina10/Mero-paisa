import uuid
from decimal import Decimal

from pydantic import BaseModel, Field

from app.modules.accounts.models import AccountType


class CreateAccountRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    account_type: AccountType
    opening_balance: Decimal = Field(default=Decimal("0"), ge=0)
    currency: str = Field(default="NPR", min_length=3, max_length=3)


class UpdateAccountRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    account_type: AccountType | None = None


class AccountOut(BaseModel):
    id: uuid.UUID
    name: str
    account_type: AccountType
    opening_balance: Decimal
    current_balance: Decimal
    currency: str
    is_archived: bool

    model_config = {"from_attributes": True}
