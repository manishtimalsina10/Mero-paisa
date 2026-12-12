import uuid
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, not_found
from app.modules.accounts.models import Account
from app.modules.accounts.schemas import CreateAccountRequest, UpdateAccountRequest


def list_accounts(db: Session, user_id: uuid.UUID, include_archived: bool) -> list[Account]:
    stmt = select(Account).where(Account.user_id == user_id)
    if not include_archived:
        stmt = stmt.where(Account.is_archived.is_(False))
    stmt = stmt.order_by(Account.created_at)
    return list(db.scalars(stmt))


def get_account_or_404(db: Session, user_id: uuid.UUID, account_id: uuid.UUID) -> Account:
    account = db.scalar(select(Account).where(Account.id == account_id, Account.user_id == user_id))
    if account is None:
        raise not_found("Account")
    return account


def get_account_locked(db: Session, user_id: uuid.UUID, account_id: uuid.UUID) -> Account:
    """Row-locks the account for the duration of the enclosing transaction.

    Used by transfers/loans so two concurrent requests touching the same
    account serialize instead of racing on `current_balance`.
    """
    account = db.scalar(
        select(Account).where(Account.id == account_id, Account.user_id == user_id).with_for_update()
    )
    if account is None:
        raise not_found("Account")
    return account


def create_account(db: Session, user_id: uuid.UUID, data: CreateAccountRequest) -> Account:
    account = Account(
        user_id=user_id,
        name=data.name,
        account_type=data.account_type,
        opening_balance=data.opening_balance,
        current_balance=data.opening_balance,
        currency=data.currency.upper(),
    )
    db.add(account)
    db.commit()
    return account


def update_account(db: Session, user_id: uuid.UUID, account_id: uuid.UUID, data: UpdateAccountRequest) -> Account:
    account = get_account_or_404(db, user_id, account_id)
    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(account, field, value)
    if updates:
        db.add(account)
        db.commit()
    return account


def archive_account(db: Session, user_id: uuid.UUID, account_id: uuid.UUID) -> Account:
    account = get_account_or_404(db, user_id, account_id)
    account.is_archived = True
    db.add(account)
    db.commit()
    return account


def adjust_balance(db: Session, account: Account, delta: Decimal) -> None:
    """Caller must have locked `account` via get_account_locked within the same transaction."""
    new_balance = account.current_balance + delta
    if new_balance < 0:
        raise bad_request(f"Insufficient balance in account '{account.name}'")
    account.current_balance = new_balance
    db.add(account)
