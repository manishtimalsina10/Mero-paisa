import uuid

from pydantic import BaseModel, Field


class CreatePaymentMethodRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    is_default: bool = False


class UpdatePaymentMethodRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    is_default: bool | None = None
    is_active: bool | None = None


class PaymentMethodOut(BaseModel):
    id: uuid.UUID
    name: str
    is_default: bool
    is_active: bool

    model_config = {"from_attributes": True}
