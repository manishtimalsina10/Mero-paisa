import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.loans import service
from app.modules.loans.models import LoanDirection, LoanStatus
from app.modules.loans.schemas import (
    CreateLoanRepaymentRequest,
    CreateLoanRequest,
    LoanOut,
    LoanRepaymentOut,
    UpdateLoanRequest,
)

router = APIRouter(prefix="/loans", tags=["loans"])


@router.get("", response_model=list[LoanOut])
def list_loans(
    current_user: CurrentUser,
    db: DbSession,
    direction: LoanDirection | None = None,
    status: LoanStatus | None = None,
):
    return service.list_loans(db, current_user.id, direction, status)


@router.post("", response_model=LoanOut, status_code=201)
def create_loan(data: CreateLoanRequest, current_user: CurrentUser, db: DbSession):
    return service.create_loan(db, current_user.id, data)


@router.get("/{loan_id}", response_model=LoanOut)
def get_loan(loan_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_loan_or_404(db, current_user.id, loan_id)


@router.patch("/{loan_id}", response_model=LoanOut)
def update_loan(loan_id: uuid.UUID, data: UpdateLoanRequest, current_user: CurrentUser, db: DbSession):
    return service.update_loan(db, current_user.id, loan_id, data)


@router.post("/{loan_id}/repayments", response_model=LoanRepaymentOut, status_code=201)
def create_repayment(
    loan_id: uuid.UUID, data: CreateLoanRepaymentRequest, current_user: CurrentUser, db: DbSession
):
    return service.create_repayment(db, current_user.id, loan_id, data)


@router.get("/{loan_id}/repayments", response_model=list[LoanRepaymentOut])
def list_repayments(loan_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.list_repayments(db, current_user.id, loan_id)
