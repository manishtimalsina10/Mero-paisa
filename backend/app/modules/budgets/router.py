import uuid
from datetime import date

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.budgets import service
from app.modules.budgets.schemas import BudgetOut, BudgetSummaryItem, CreateBudgetRequest, UpdateBudgetRequest

router = APIRouter(prefix="/budgets", tags=["budgets"])


def _default_period(year: int | None, month: int | None) -> tuple[int, int]:
    today = date.today()
    return year or today.year, month or today.month


@router.get("", response_model=list[BudgetOut])
def list_budgets(current_user: CurrentUser, db: DbSession, year: int | None = None, month: int | None = None):
    y, m = _default_period(year, month)
    return service.list_budgets(db, current_user.id, y, m)


@router.post("", response_model=BudgetOut, status_code=201)
def create_budget(data: CreateBudgetRequest, current_user: CurrentUser, db: DbSession):
    return service.create_budget(db, current_user.id, data)


@router.patch("/{budget_id}", response_model=BudgetOut)
def update_budget(budget_id: uuid.UUID, data: UpdateBudgetRequest, current_user: CurrentUser, db: DbSession):
    return service.update_budget(db, current_user.id, budget_id, data)


@router.delete("/{budget_id}", status_code=204)
def delete_budget(budget_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    service.delete_budget(db, current_user.id, budget_id)


@router.get("/summary", response_model=list[BudgetSummaryItem])
def budget_summary(current_user: CurrentUser, db: DbSession, year: int | None = None, month: int | None = None):
    y, m = _default_period(year, month)
    return service.summarize_budgets(db, current_user.id, y, m)
