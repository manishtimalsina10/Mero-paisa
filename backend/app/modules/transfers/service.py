import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.dependencies import Pagination
from app.core.exceptions import not_found
from app.modules.accounts.service import adjust_balance, get_account_locked
from app.modules.transfers.models import Transfer
from app.modules.transfers.schemas import CreateTransferRequest


def list_transfers(db: Session, user_id: uuid.UUID, pagination: Pagination) -> list[Transfer]:
    stmt = (
        select(Transfer)
        .where(Transfer.user_id == user_id)
        .order_by(Transfer.transfer_date.desc(), Transfer.created_at.desc())
        .offset(pagination.offset)
        .limit(pagination.page_size)
    )
    return list(db.scalars(stmt))


def get_transfer_or_404(db: Session, user_id: uuid.UUID, transfer_id: uuid.UUID) -> Transfer:
    transfer = db.scalar(select(Transfer).where(Transfer.id == transfer_id, Transfer.user_id == user_id))
    if transfer is None:
        raise not_found("Transfer")
    return transfer


def create_transfer(db: Session, user_id: uuid.UUID, data: CreateTransferRequest) -> Transfer:
    # Lock both accounts in a stable order (by id) regardless of transfer
    # direction, so two concurrent transfers between the same pair of
    # accounts always acquire their locks in the same sequence and never
    # deadlock against each other.
    first_id, second_id = sorted([data.from_account_id, data.to_account_id], key=str)
    locked = {first_id: get_account_locked(db, user_id, first_id)}
    locked[second_id] = get_account_locked(db, user_id, second_id)

    from_account = locked[data.from_account_id]
    to_account = locked[data.to_account_id]

    adjust_balance(db, from_account, -data.amount)
    adjust_balance(db, to_account, data.amount)

    transfer = Transfer(
        user_id=user_id,
        from_account_id=data.from_account_id,
        to_account_id=data.to_account_id,
        amount=data.amount,
        description=data.description,
        transfer_date=data.transfer_date,
    )
    db.add(transfer)
    db.commit()
    return transfer
