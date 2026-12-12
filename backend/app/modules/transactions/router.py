import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Header, Response

from app.core.dependencies import CurrentUser, DbSession, Pagination
from app.modules.idempotency import service as idempotency_service
from app.modules.transactions import service
from app.modules.transactions.models import TransactionType
from app.modules.transactions.schemas import (
    CreateTransactionRequest,
    TransactionListResponse,
    TransactionOut,
    UpdateTransactionRequest,
)

router = APIRouter(prefix="/transactions", tags=["transactions"])

IDEMPOTENCY_SCOPE = "transaction_create"


@router.get("", response_model=TransactionListResponse)
def list_transactions(
    current_user: CurrentUser,
    db: DbSession,
    page: int = 1,
    page_size: int = 20,
    date_from: date | None = None,
    date_to: date | None = None,
    account_id: uuid.UUID | None = None,
    category_id: uuid.UUID | None = None,
    type: TransactionType | None = None,
    q: str | None = None,
):
    pagination = Pagination(page=page, page_size=page_size)
    items, total = service.list_transactions(
        db, current_user.id, pagination, date_from, date_to, account_id, category_id, type, q
    )
    return TransactionListResponse(
        items=items, total=total, page=pagination.page, page_size=pagination.page_size
    )


@router.post("", response_model=TransactionOut, status_code=201)
def create_transaction(
    data: CreateTransactionRequest,
    current_user: CurrentUser,
    db: DbSession,
    response: Response,
    idempotency_key: Annotated[str | None, Header(alias="Idempotency-Key")] = None,
):
    if idempotency_key:
        cached = idempotency_service.get_cached_response(db, current_user.id, IDEMPOTENCY_SCOPE, idempotency_key)
        if cached is not None:
            response.status_code = cached["status"]
            return cached["body"]

    transaction = service.create_transaction(db, current_user.id, data)
    out = TransactionOut.model_validate(transaction)

    if idempotency_key:
        idempotency_service.store_response(
            db, current_user.id, IDEMPOTENCY_SCOPE, idempotency_key, 201, out.model_dump(mode="json")
        )

    return out


@router.get("/{transaction_id}", response_model=TransactionOut)
def get_transaction(transaction_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_transaction_or_404(db, current_user.id, transaction_id)


@router.patch("/{transaction_id}", response_model=TransactionOut)
def update_transaction(
    transaction_id: uuid.UUID, data: UpdateTransactionRequest, current_user: CurrentUser, db: DbSession
):
    return service.update_transaction(db, current_user.id, transaction_id, data)


@router.delete("/{transaction_id}", status_code=204)
def delete_transaction(transaction_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    service.delete_transaction(db, current_user.id, transaction_id)
