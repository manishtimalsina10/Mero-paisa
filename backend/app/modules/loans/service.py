import uuid
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, not_found
from app.modules.accounts.service import adjust_balance, get_account_locked
from app.modules.loans.models import Loan, LoanDirection, LoanRepayment, LoanStatus
from app.modules.loans.schemas import CreateLoanRepaymentRequest, CreateLoanRequest, UpdateLoanRequest
from app.modules.notifications.service import notify_loan_due


def _amount_repaid(db: Session, loan_id: uuid.UUID) -> Decimal:
    total = db.scalar(
        select(func.coalesce(func.sum(LoanRepayment.amount), 0)).where(LoanRepayment.loan_id == loan_id)
    )
    return total or Decimal("0")


def _attach_computed_fields(db: Session, loan: Loan) -> Loan:
    repaid = _amount_repaid(db, loan.id)
    loan.amount_repaid = repaid
    loan.remaining_balance = loan.principal_amount - repaid
    return loan


def list_loans(
    db: Session, user_id: uuid.UUID, direction: LoanDirection | None, status: LoanStatus | None
) -> list[Loan]:
    stmt = select(Loan).where(Loan.user_id == user_id)
    if direction is not None:
        stmt = stmt.where(Loan.direction == direction)
    if status is not None:
        stmt = stmt.where(Loan.status == status)
    stmt = stmt.order_by(Loan.loan_date.desc())
    loans = list(db.scalars(stmt))
    return [_attach_computed_fields(db, loan) for loan in loans]


def get_loan_or_404(db: Session, user_id: uuid.UUID, loan_id: uuid.UUID) -> Loan:
    loan = db.scalar(select(Loan).where(Loan.id == loan_id, Loan.user_id == user_id))
    if loan is None:
        raise not_found("Loan")
    return _attach_computed_fields(db, loan)


def create_loan(db: Session, user_id: uuid.UUID, data: CreateLoanRequest) -> Loan:
    account = get_account_locked(db, user_id, data.account_id)

    # Lending money moves cash OUT (debit) and creates a receivable.
    # Borrowing money moves cash IN (credit) and creates a liability.
    # Neither is an income/expense transaction — both are balance-sheet moves,
    # recorded only in `loans`, never in `transactions`.
    delta = -data.principal_amount if data.direction == LoanDirection.lent else data.principal_amount
    adjust_balance(db, account, delta)

    loan = Loan(
        user_id=user_id,
        direction=data.direction,
        counterparty_name=data.counterparty_name,
        principal_amount=data.principal_amount,
        loan_date=data.loan_date,
        due_date=data.due_date,
        description=data.description,
        account_id=data.account_id,
        status=LoanStatus.active,
    )
    db.add(loan)
    db.commit()
    return _attach_computed_fields(db, loan)


def update_loan(db: Session, user_id: uuid.UUID, loan_id: uuid.UUID, data: UpdateLoanRequest) -> Loan:
    loan = db.scalar(select(Loan).where(Loan.id == loan_id, Loan.user_id == user_id))
    if loan is None:
        raise not_found("Loan")
    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(loan, field, value)
    if updates:
        db.add(loan)
        db.commit()
    return _attach_computed_fields(db, loan)


def list_repayments(db: Session, user_id: uuid.UUID, loan_id: uuid.UUID) -> list[LoanRepayment]:
    get_loan_or_404(db, user_id, loan_id)
    stmt = (
        select(LoanRepayment)
        .where(LoanRepayment.loan_id == loan_id, LoanRepayment.user_id == user_id)
        .order_by(LoanRepayment.repayment_date.desc())
    )
    return list(db.scalars(stmt))


def create_repayment(
    db: Session, user_id: uuid.UUID, loan_id: uuid.UUID, data: CreateLoanRepaymentRequest
) -> LoanRepayment:
    loan = db.scalar(select(Loan).where(Loan.id == loan_id, Loan.user_id == user_id))
    if loan is None:
        raise not_found("Loan")
    if loan.status == LoanStatus.settled:
        raise bad_request("This loan is already settled")

    already_repaid = _amount_repaid(db, loan_id)
    remaining = loan.principal_amount - already_repaid
    if data.amount > remaining:
        raise bad_request(f"Repayment amount exceeds the remaining balance of {remaining}")

    account = get_account_locked(db, user_id, data.account_id)

    # Repaying a loan lent out brings cash BACK IN; repaying a loan borrowed
    # sends cash OUT. Principal repayment is never income or expense.
    delta = data.amount if loan.direction == LoanDirection.lent else -data.amount
    adjust_balance(db, account, delta)

    repayment = LoanRepayment(
        loan_id=loan_id,
        user_id=user_id,
        amount=data.amount,
        repayment_date=data.repayment_date,
        account_id=data.account_id,
        notes=data.notes,
    )
    db.add(repayment)

    new_total_repaid = already_repaid + data.amount
    loan.status = LoanStatus.settled if new_total_repaid >= loan.principal_amount else LoanStatus.partially_repaid
    db.add(loan)
    db.commit()
    return repayment


def flag_due_loans_for_notification(db: Session, user_id: uuid.UUID, as_of) -> None:
    """Intended to be invoked by a daily scheduled job per user (or across all
    users in a batch); raises an in-app notification for any active/partially
    repaid loan whose due_date has arrived."""
    stmt = select(Loan).where(
        Loan.user_id == user_id,
        Loan.due_date.is_not(None),
        Loan.due_date <= as_of,
        Loan.status != LoanStatus.settled,
    )
    for loan in db.scalars(stmt):
        notify_loan_due(db, user_id, loan.id, loan.counterparty_name)
