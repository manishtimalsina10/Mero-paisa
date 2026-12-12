import uuid
from typing import Annotated

from fastapi import APIRouter, Header, Response

from app.core.dependencies import CurrentUser, DbSession, Pagination
from app.modules.idempotency import service as idempotency_service
from app.modules.transfers import service
from app.modules.transfers.schemas import CreateTransferRequest, TransferOut

router = APIRouter(prefix="/transfers", tags=["transfers"])

IDEMPOTENCY_SCOPE = "transfer_create"


@router.get("", response_model=list[TransferOut])
def list_transfers(current_user: CurrentUser, db: DbSession, page: int = 1, page_size: int = 20):
    pagination = Pagination(page=page, page_size=page_size)
    return service.list_transfers(db, current_user.id, pagination)


@router.post("", response_model=TransferOut, status_code=201)
def create_transfer(
    data: CreateTransferRequest,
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

    transfer = service.create_transfer(db, current_user.id, data)
    out = TransferOut.model_validate(transfer)

    if idempotency_key:
        idempotency_service.store_response(
            db, current_user.id, IDEMPOTENCY_SCOPE, idempotency_key, 201, out.model_dump(mode="json")
        )

    return out


@router.get("/{transfer_id}", response_model=TransferOut)
def get_transfer(transfer_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_transfer_or_404(db, current_user.id, transfer_id)
