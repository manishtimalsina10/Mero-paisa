import calendar
import uuid
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal

from sqlalchemy import extract, func, select
from sqlalchemy.orm import Session

from app.modules.accounts.models import Account
from app.modules.categories.models import Category
from app.modules.loans.models import Loan, LoanDirection, LoanRepayment, LoanStatus
from app.modules.reports.schemas import (
    AccountBalanceItem,
    CategoryBreakdownItem,
    LoansSummary,
    PeriodSummary,
    SavingsTrendPoint,
)
from app.modules.transactions.models import Transaction, TransactionType


def _period_bounds(period: str, anchor: date) -> tuple[date, date]:
    if period == "daily":
        return anchor, anchor
    if period == "weekly":
        start = anchor - timedelta(days=anchor.weekday())
        return start, start + timedelta(days=6)
    if period == "monthly":
        last_day = calendar.monthrange(anchor.year, anchor.month)[1]
        return date(anchor.year, anchor.month, 1), date(anchor.year, anchor.month, last_day)
    if period == "yearly":
        return date(anchor.year, 1, 1), date(anchor.year, 12, 31)
    raise ValueError(f"Unknown period '{period}'")


def _income_expense_totals(
    db: Session, user_id: uuid.UUID, start: date, end: date
) -> tuple[Decimal, Decimal]:
    stmt = select(Transaction.type, func.coalesce(func.sum(Transaction.amount), 0)).where(
        Transaction.user_id == user_id,
        Transaction.transaction_date >= start,
        Transaction.transaction_date <= end,
    ).group_by(Transaction.type)
    totals = {row[0]: row[1] for row in db.execute(stmt)}
    return (
        totals.get(TransactionType.income, Decimal("0")),
        totals.get(TransactionType.expense, Decimal("0")),
    )


def period_summary(db: Session, user_id: uuid.UUID, period: str, anchor: date) -> PeriodSummary:
    start, end = _period_bounds(period, anchor)
    income, expense = _income_expense_totals(db, user_id, start, end)
    return PeriodSummary(period_start=start, period_end=end, total_income=income, total_expense=expense, net_savings=income - expense)


def by_category(
    db: Session, user_id: uuid.UUID, start: date, end: date, type_: TransactionType
) -> list[CategoryBreakdownItem]:
    stmt = (
        select(Category.id, Category.name, func.coalesce(func.sum(Transaction.amount), 0))
        .join(Transaction, Transaction.category_id == Category.id)
        .where(
            Transaction.user_id == user_id,
            Transaction.type == type_,
            Transaction.transaction_date >= start,
            Transaction.transaction_date <= end,
        )
        .group_by(Category.id, Category.name)
        .order_by(func.sum(Transaction.amount).desc())
    )
    return [
        CategoryBreakdownItem(category_id=row[0], category_name=row[1], total=row[2]) for row in db.execute(stmt)
    ]


def by_account(db: Session, user_id: uuid.UUID) -> list[AccountBalanceItem]:
    stmt = select(Account.id, Account.name, Account.current_balance).where(
        Account.user_id == user_id, Account.is_archived.is_(False)
    )
    return [AccountBalanceItem(account_id=row[0], account_name=row[1], current_balance=row[2]) for row in db.execute(stmt)]


def savings_trend(db: Session, user_id: uuid.UUID, start: date, end: date) -> list[SavingsTrendPoint]:
    stmt = (
        select(
            extract("year", Transaction.transaction_date).label("y"),
            extract("month", Transaction.transaction_date).label("m"),
            Transaction.type,
            func.coalesce(func.sum(Transaction.amount), 0),
        )
        .where(
            Transaction.user_id == user_id,
            Transaction.transaction_date >= start,
            Transaction.transaction_date <= end,
        )
        .group_by("y", "m", Transaction.type)
        .order_by("y", "m")
    )
    buckets: dict[tuple[int, int], dict[TransactionType, Decimal]] = {}
    for year, month, type_, total in db.execute(stmt):
        key = (int(year), int(month))
        buckets.setdefault(key, {})[type_] = total

    points = []
    for (year, month), totals in sorted(buckets.items()):
        income = totals.get(TransactionType.income, Decimal("0"))
        expense = totals.get(TransactionType.expense, Decimal("0"))
        points.append(
            SavingsTrendPoint(
                period_start=date(year, month, 1), total_income=income, total_expense=expense, net_savings=income - expense
            )
        )
    return points


@dataclass
class LoanTotals:
    lent_outstanding: Decimal
    borrowed_outstanding: Decimal


def loans_summary(db: Session, user_id: uuid.UUID) -> LoansSummary:
    stmt = select(Loan.direction, Loan.id, Loan.principal_amount).where(
        Loan.user_id == user_id, Loan.status != LoanStatus.settled
    )
    lent_outstanding = Decimal("0")
    borrowed_outstanding = Decimal("0")
    for direction, loan_id, principal in db.execute(stmt):
        repaid = db.scalar(
            select(func.coalesce(func.sum(LoanRepayment.amount), 0)).where(LoanRepayment.loan_id == loan_id)
        ) or Decimal("0")
        remaining = principal - repaid
        if direction == LoanDirection.lent:
            lent_outstanding += remaining
        else:
            borrowed_outstanding += remaining
    return LoansSummary(total_lent_outstanding=lent_outstanding, total_borrowed_outstanding=borrowed_outstanding)


def total_balance(db: Session, user_id: uuid.UUID) -> Decimal:
    total = db.scalar(
        select(func.coalesce(func.sum(Account.current_balance), 0)).where(
            Account.user_id == user_id, Account.is_archived.is_(False)
        )
    )
    return total or Decimal("0")
