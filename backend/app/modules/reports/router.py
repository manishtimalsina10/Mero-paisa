from datetime import date as date_type

from fastapi import APIRouter, Query

from app.core.dependencies import CurrentUser, DbSession
from app.modules.reports import service
from app.modules.reports.schemas import (
    AccountBalanceItem,
    CategoryBreakdownItem,
    LoansSummary,
    PeriodSummary,
    SavingsTrendPoint,
)
from app.modules.transactions.models import TransactionType

router = APIRouter(prefix="/reports", tags=["reports"])


@router.get("/summary", response_model=PeriodSummary)
def summary(
    current_user: CurrentUser,
    db: DbSession,
    period: str = "monthly",
    anchor_date: date_type | None = Query(default=None, alias="date"),
):
    return service.period_summary(db, current_user.id, period, anchor_date or date_type.today())


@router.get("/by-category", response_model=list[CategoryBreakdownItem])
def report_by_category(
    current_user: CurrentUser,
    db: DbSession,
    date_from: date_type = Query(alias="from"),
    date_to: date_type = Query(alias="to"),
    type: TransactionType = TransactionType.expense,
):
    return service.by_category(db, current_user.id, date_from, date_to, type)


@router.get("/by-account", response_model=list[AccountBalanceItem])
def report_by_account(current_user: CurrentUser, db: DbSession):
    return service.by_account(db, current_user.id)


@router.get("/savings-trend", response_model=list[SavingsTrendPoint])
def report_savings_trend(
    current_user: CurrentUser,
    db: DbSession,
    date_from: date_type = Query(alias="from"),
    date_to: date_type = Query(alias="to"),
):
    return service.savings_trend(db, current_user.id, date_from, date_to)


@router.get("/loans-summary", response_model=LoansSummary)
def report_loans_summary(current_user: CurrentUser, db: DbSession):
    return service.loans_summary(db, current_user.id)
