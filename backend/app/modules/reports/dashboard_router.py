from datetime import date

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession, Pagination
from app.modules.reports import service
from app.modules.reports.schemas import DashboardResponse
from app.modules.transactions.models import TransactionType
from app.modules.transactions.service import list_transactions

router = APIRouter(tags=["dashboard"])


@router.get("/dashboard", response_model=DashboardResponse)
def dashboard(current_user: CurrentUser, db: DbSession):
    today = date.today()
    period = service.period_summary(db, current_user.id, "monthly", today)
    breakdown = service.by_category(
        db, current_user.id, period.period_start, period.period_end, TransactionType.expense
    )
    loans = service.loans_summary(db, current_user.id)
    recent, _ = list_transactions(db, current_user.id, Pagination(page=1, page_size=5))

    return DashboardResponse(
        total_balance=service.total_balance(db, current_user.id),
        monthly_income=period.total_income,
        monthly_expense=period.total_expense,
        net_savings=period.net_savings,
        money_lent_outstanding=loans.total_lent_outstanding,
        money_borrowed_outstanding=loans.total_borrowed_outstanding,
        category_breakdown=breakdown,
        recent_transactions=recent,
    )
