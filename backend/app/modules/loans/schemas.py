import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel, Field

from app.modules.loans.models import LoanDirection, LoanStatus


class CreateLoanRequest(BaseModel):
    direction: LoanDirection
    counterparty_name: str = Field(min_length=1, max_length=150)
    principal_amount: Decimal = Field(gt=0)
    loan_date: date
    due_date: date | None = None
    description: str | None = None
    account_id: uuid.UUID


class UpdateLoanRequest(BaseModel):
    counterparty_name: str | None = Field(default=None, min_length=1, max_length=150)
    due_date: date | None = None
    description: str | None = None


class CreateLoanRepaymentRequest(BaseModel):
    amount: Decimal = Field(gt=0)
    repayment_date: date
    account_id: uuid.UUID
    notes: str | None = None


class LoanRepaymentOut(BaseModel):
    id: uuid.UUID
    loan_id: uuid.UUID
    amount: Decimal
    repayment_date: date
    account_id: uuid.UUID
    notes: str | None

    model_config = {"from_attributes": True}


class LoanOut(BaseModel):
    id: uuid.UUID
    direction: LoanDirection
    counterparty_name: str
    principal_amount: Decimal
    loan_date: date
    due_date: date | None
    description: str | None
    account_id: uuid.UUID
    status: LoanStatus
    amount_repaid: Decimal
    remaining_balance: Decimal

    model_config = {"from_attributes": True}
