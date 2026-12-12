import uuid
from decimal import Decimal

from sqlalchemy import extract, func, select
from sqlalchemy.orm import Session

from app.core.exceptions import conflict, not_found
from app.modules.budgets.models import Budget, BudgetScope
from app.modules.budgets.schemas import BudgetSummaryItem, CreateBudgetRequest, UpdateBudgetRequest
from app.modules.notifications.service import notify_budget_threshold
from app.modules.transactions.models import Transaction, TransactionType


def list_budgets(db: Session, user_id: uuid.UUID, year: int, month: int) -> list[Budget]:
    stmt = select(Budget).where(
        Budget.user_id == user_id, Budget.period_year == year, Budget.period_month == month
    )
    return list(db.scalars(stmt))


def get_budget_or_404(db: Session, user_id: uuid.UUID, budget_id: uuid.UUID) -> Budget:
    budget = db.scalar(select(Budget).where(Budget.id == budget_id, Budget.user_id == user_id))
    if budget is None:
        raise not_found("Budget")
    return budget


def create_budget(db: Session, user_id: uuid.UUID, data: CreateBudgetRequest) -> Budget:
    existing = db.scalar(
        select(Budget).where(
            Budget.user_id == user_id,
            Budget.scope == data.scope,
            Budget.category_id == data.category_id,
            Budget.period_year == data.period_year,
            Budget.period_month == data.period_month,
        )
    )
    if existing is not None:
        raise conflict("A budget for this scope/category/month already exists")

    budget = Budget(
        user_id=user_id,
        scope=data.scope,
        category_id=data.category_id,
        period_month=data.period_month,
        period_year=data.period_year,
        amount_limit=data.amount_limit,
    )
    db.add(budget)
    db.commit()
    return budget


def update_budget(db: Session, user_id: uuid.UUID, budget_id: uuid.UUID, data: UpdateBudgetRequest) -> Budget:
    budget = get_budget_or_404(db, user_id, budget_id)
    budget.amount_limit = data.amount_limit
    db.add(budget)
    db.commit()
    return budget


def delete_budget(db: Session, user_id: uuid.UUID, budget_id: uuid.UUID) -> None:
    budget = get_budget_or_404(db, user_id, budget_id)
    db.delete(budget)
    db.commit()


def _spent_amount(db: Session, user_id: uuid.UUID, budget: Budget) -> Decimal:
    stmt = select(func.coalesce(func.sum(Transaction.amount), 0)).where(
        Transaction.user_id == user_id,
        Transaction.type == TransactionType.expense,
        extract("year", Transaction.transaction_date) == budget.period_year,
        extract("month", Transaction.transaction_date) == budget.period_month,
    )
    if budget.scope == BudgetScope.category:
        stmt = stmt.where(Transaction.category_id == budget.category_id)
    return db.scalar(stmt) or Decimal("0")


def summarize_budgets(db: Session, user_id: uuid.UUID, year: int, month: int) -> list[BudgetSummaryItem]:
    budgets = list_budgets(db, user_id, year, month)
    summary = []
    for budget in budgets:
        spent = _spent_amount(db, user_id, budget)
        remaining = budget.amount_limit - spent
        utilization_pct = (spent / budget.amount_limit * 100) if budget.amount_limit > 0 else Decimal("0")
        summary.append(
            BudgetSummaryItem(
                budget=budget, spent=spent, remaining=remaining, utilization_pct=utilization_pct.quantize(Decimal("0.01"))
            )
        )
    return summary


def check_budget_thresholds(db: Session, user_id: uuid.UUID, category_id: uuid.UUID, year: int, month: int) -> None:
    """Called after an expense transaction is saved; raises in-app notifications
    at 80% and 100% utilization for any budget (overall or this category) covering
    this period. Safe to call even if no budget exists for the period."""
    stmt = select(Budget).where(
        Budget.user_id == user_id,
        Budget.period_year == year,
        Budget.period_month == month,
    )
    budgets = [
        b
        for b in db.scalars(stmt)
        if b.scope == BudgetScope.overall or b.category_id == category_id
    ]
    for budget in budgets:
        spent = _spent_amount(db, user_id, budget)
        if budget.amount_limit <= 0:
            continue
        utilization = spent / budget.amount_limit
        if utilization >= 1:
            notify_budget_threshold(db, user_id, budget.id, 100)
        elif utilization >= Decimal("0.8"):
            notify_budget_threshold(db, user_id, budget.id, 80)
