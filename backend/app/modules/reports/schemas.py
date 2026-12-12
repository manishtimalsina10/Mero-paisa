import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel

from app.modules.transactions.schemas import TransactionOut


class PeriodSummary(BaseModel):
    period_start: date
    period_end: date
    total_income: Decimal
    total_expense: Decimal
    net_savings: Decimal


class CategoryBreakdownItem(BaseModel):
    category_id: uuid.UUID
    category_name: str
    total: Decimal


class AccountBalanceItem(BaseModel):
    account_id: uuid.UUID
    account_name: str
    current_balance: Decimal


class SavingsTrendPoint(BaseModel):
    period_start: date
    total_income: Decimal
    total_expense: Decimal
    net_savings: Decimal


class LoansSummary(BaseModel):
    total_lent_outstanding: Decimal
    total_borrowed_outstanding: Decimal


class DashboardResponse(BaseModel):
    total_balance: Decimal
    monthly_income: Decimal
    monthly_expense: Decimal
    net_savings: Decimal
    money_lent_outstanding: Decimal
    money_borrowed_outstanding: Decimal
    category_breakdown: list[CategoryBreakdownItem]
    recent_transactions: list[TransactionOut]
