import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.detected_signals import service
from app.modules.detected_signals.schemas import (
    ConfirmAsTransactionRequest,
    ConfirmAsTransferRequest,
    DetectedSignalOut,
    IngestSignalRequest,
)
from app.modules.transactions.schemas import TransactionOut
from app.modules.transfers.schemas import TransferOut

router = APIRouter(prefix="/detected-signals", tags=["detected-signals"])


@router.post("", response_model=DetectedSignalOut, status_code=201)
def ingest_signal(data: IngestSignalRequest, current_user: CurrentUser, db: DbSession) -> DetectedSignalOut:
    signal = service.ingest_signal(db, current_user.id, data)
    return DetectedSignalOut.model_validate(signal)


@router.get("", response_model=list[DetectedSignalOut])
def list_pending_signals(current_user: CurrentUser, db: DbSession) -> list[DetectedSignalOut]:
    signals = service.list_pending_signals(db, current_user.id)
    return [DetectedSignalOut.model_validate(s) for s in signals]


@router.post("/{signal_id}/confirm-transaction", response_model=TransactionOut)
def confirm_as_transaction(
    signal_id: uuid.UUID, data: ConfirmAsTransactionRequest, current_user: CurrentUser, db: DbSession
) -> TransactionOut:
    transaction = service.confirm_as_transaction(db, current_user.id, signal_id, data)
    return TransactionOut.model_validate(transaction)


@router.post("/{signal_id}/confirm-transfer", response_model=TransferOut)
def confirm_as_transfer(
    signal_id: uuid.UUID, data: ConfirmAsTransferRequest, current_user: CurrentUser, db: DbSession
) -> TransferOut:
    transfer = service.confirm_as_transfer(db, current_user.id, signal_id, data)
    return TransferOut.model_validate(transfer)


@router.post("/{signal_id}/dismiss", status_code=204)
def dismiss_signal(signal_id: uuid.UUID, current_user: CurrentUser, db: DbSession) -> None:
    service.dismiss_signal(db, current_user.id, signal_id)
