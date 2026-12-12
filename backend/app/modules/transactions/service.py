import uuid
from datetime import date
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.dependencies import Pagination
from app.core.exceptions import not_found
from app.modules.accounts.service import adjust_balance, get_account_locked
from app.modules.categories.service import get_category_or_404
from app.modules.transactions.models import Transaction, TransactionType
from app.modules.transactions.schemas import CreateTransactionRequest, UpdateTransactionRequest


def _signed_delta(amount: Decimal, type_: TransactionType) -> Decimal:
    return amount if type_ == TransactionType.income else -amount


def list_transactions(
    db: Session,
    user_id: uuid.UUID,
    pagination: Pagination,
    date_from: date | None = None,
    date_to: date | None = None,
    account_id: uuid.UUID | None = None,
    category_id: uuid.UUID | None = None,
    type_: TransactionType | None = None,
    search: str | None = None,
) -> tuple[list[Transaction], int]:
    stmt = select(Transaction).where(Transaction.user_id == user_id)
    if date_from is not None:
        stmt = stmt.where(Transaction.transaction_date >= date_from)
    if date_to is not None:
        stmt = stmt.where(Transaction.transaction_date <= date_to)
    if account_id is not None:
        stmt = stmt.where(Transaction.account_id == account_id)
    if category_id is not None:
        stmt = stmt.where(Transaction.category_id == category_id)
    if type_ is not None:
        stmt = stmt.where(Transaction.type == type_)
    if search:
        stmt = stmt.where(Transaction.description.ilike(f"%{search}%"))

    total = db.scalar(select(func.count()).select_from(stmt.subquery())) or 0
    stmt = stmt.order_by(Transaction.transaction_date.desc(), Transaction.created_at.desc())
    stmt = stmt.offset(pagination.offset).limit(pagination.page_size)
    items = list(db.scalars(stmt))
    return items, total


def get_transaction_or_404(db: Session, user_id: uuid.UUID, transaction_id: uuid.UUID) -> Transaction:
    transaction = db.scalar(
        select(Transaction).where(Transaction.id == transaction_id, Transaction.user_id == user_id)
    )
    if transaction is None:
        raise not_found("Transaction")
    return transaction


def create_transaction(db: Session, user_id: uuid.UUID, data: CreateTransactionRequest) -> Transaction:
    get_category_or_404(db, user_id, data.category_id)
    account = get_account_locked(db, user_id, data.account_id)

    transaction = Transaction(
        user_id=user_id,
        account_id=data.account_id,
        category_id=data.category_id,
        payment_method_id=data.payment_method_id,
        type=data.type,
        amount=data.amount,
        description=data.description,
        notes=data.notes,
        transaction_date=data.transaction_date,
        source=data.source,
    )
    adjust_balance(db, account, _signed_delta(data.amount, data.type))
    db.add(transaction)
    db.commit()

    if data.type == TransactionType.expense:
        from app.modules.budgets.service import check_budget_thresholds  # local import avoids a budgets<->transactions cycle

        check_budget_thresholds(
            db, user_id, data.category_id, data.transaction_date.year, data.transaction_date.month
        )

    return transaction


def update_transaction(
    db: Session, user_id: uuid.UUID, transaction_id: uuid.UUID, data: UpdateTransactionRequest
) -> Transaction:
    transaction = get_transaction_or_404(db, user_id, transaction_id)

    new_account_id = data.account_id or transaction.account_id
    new_category_id = data.category_id or transaction.category_id
    new_amount = data.amount if data.amount is not None else transaction.amount

    if new_category_id != transaction.category_id:
        get_category_or_404(db, user_id, new_category_id)

    old_account_id = transaction.account_id
    if old_account_id == new_account_id:
        account = get_account_locked(db, user_id, old_account_id)
        net_delta = _signed_delta(new_amount, transaction.type) - _signed_delta(transaction.amount, transaction.type)
        adjust_balance(db, account, net_delta)
    else:
        # Lock both accounts in a stable order to avoid deadlocking against a
        # concurrent update/transfer that touches the same pair of accounts.
        first_id, second_id = sorted([old_account_id, new_account_id], key=str)
        locked = {first_id: get_account_locked(db, user_id, first_id)}
        locked[second_id] = get_account_locked(db, user_id, second_id)
        adjust_balance(db, locked[old_account_id], -_signed_delta(transaction.amount, transaction.type))
        adjust_balance(db, locked[new_account_id], _signed_delta(new_amount, transaction.type))

    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(transaction, field, value)

    db.add(transaction)
    db.commit()
    return transaction


def delete_transaction(db: Session, user_id: uuid.UUID, transaction_id: uuid.UUID) -> None:
    transaction = get_transaction_or_404(db, user_id, transaction_id)
    account = get_account_locked(db, user_id, transaction.account_id)
    adjust_balance(db, account, -_signed_delta(transaction.amount, transaction.type))
    db.delete(transaction)
    db.commit()
