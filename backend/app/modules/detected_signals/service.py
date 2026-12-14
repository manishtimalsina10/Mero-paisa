import uuid
from datetime import timedelta
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, not_found
from app.modules.detected_signals.models import DetectedSignal, SignalDirection, SignalStatus
from app.modules.detected_signals.parsers import parse_signal_text
from app.modules.detected_signals.schemas import (
    ConfirmAsTransactionRequest,
    ConfirmAsTransferRequest,
    IngestSignalRequest,
)
from app.modules.transactions.models import TransactionSource, TransactionType
from app.modules.transactions.schemas import CreateTransactionRequest
from app.modules.transactions.service import create_transaction
from app.modules.transfers.schemas import CreateTransferRequest
from app.modules.transfers.service import create_transfer

# How close together a debit and a credit signal must land to be treated as
# one transfer between the user's own accounts, rather than two unrelated
# income/expense events -- e.g. a bank's debit SMS and eSewa's matching
# credit notification for the same top-up typically arrive within a couple
# minutes of each other.
CORRELATION_WINDOW = timedelta(minutes=10)
_AMOUNT_TOLERANCE = Decimal("0.01")


def ingest_signal(db: Session, user_id: uuid.UUID, data: IngestSignalRequest) -> DetectedSignal:
    amount, direction, account_hint = parse_signal_text(data.raw_text)

    signal = DetectedSignal(
        user_id=user_id,
        source=data.source,
        sender_identifier=data.sender_identifier,
        raw_text=data.raw_text,
        detected_at=data.detected_at,
        parsed_amount=amount,
        parsed_direction=direction,
        parsed_account_hint=account_hint,
        status=SignalStatus.unmatched,
    )
    db.add(signal)
    db.flush()

    if amount is not None and direction is not None:
        _try_pair(db, user_id, signal)

    db.commit()
    return signal


def _try_pair(db: Session, user_id: uuid.UUID, signal: DetectedSignal) -> None:
    opposite = SignalDirection.credit if signal.parsed_direction == SignalDirection.debit else SignalDirection.debit
    window_start = signal.detected_at - CORRELATION_WINDOW
    window_end = signal.detected_at + CORRELATION_WINDOW

    candidates = db.scalars(
        select(DetectedSignal)
        .where(
            DetectedSignal.user_id == user_id,
            DetectedSignal.id != signal.id,
            DetectedSignal.status == SignalStatus.unmatched,
            DetectedSignal.parsed_direction == opposite,
            DetectedSignal.parsed_amount.isnot(None),
            DetectedSignal.detected_at >= window_start,
            DetectedSignal.detected_at <= window_end,
        )
        .order_by(DetectedSignal.detected_at.desc())
    )
    # Several opposite-direction signals can land in the same window (e.g. two
    # unrelated debits before a credit arrives) -- take the most recent one
    # whose amount actually matches, not just the most recent one overall.
    candidate = next(
        (c for c in candidates if abs(c.parsed_amount - signal.parsed_amount) <= _AMOUNT_TOLERANCE),
        None,
    )
    if candidate is None:
        return

    signal.status = SignalStatus.matched
    candidate.status = SignalStatus.matched
    signal.paired_signal_id = candidate.id
    candidate.paired_signal_id = signal.id


def list_pending_signals(db: Session, user_id: uuid.UUID) -> list[DetectedSignal]:
    stmt = (
        select(DetectedSignal)
        .where(
            DetectedSignal.user_id == user_id,
            DetectedSignal.status.in_([SignalStatus.unmatched, SignalStatus.matched]),
        )
        .order_by(DetectedSignal.detected_at.desc())
    )
    return list(db.scalars(stmt))


def get_signal_or_404(db: Session, user_id: uuid.UUID, signal_id: uuid.UUID) -> DetectedSignal:
    signal = db.scalar(
        select(DetectedSignal).where(DetectedSignal.id == signal_id, DetectedSignal.user_id == user_id)
    )
    if signal is None:
        raise not_found("Detected signal")
    return signal


def confirm_as_transaction(db: Session, user_id: uuid.UUID, signal_id: uuid.UUID, data: ConfirmAsTransactionRequest):
    signal = get_signal_or_404(db, user_id, signal_id)
    if signal.status != SignalStatus.unmatched:
        raise bad_request("This signal has already been reviewed, or is paired as a transfer instead")
    if signal.parsed_amount is None or signal.parsed_direction is None:
        raise bad_request("This signal could not be parsed into an amount and direction -- dismiss it instead")

    type_ = TransactionType.expense if signal.parsed_direction == SignalDirection.debit else TransactionType.income
    transaction = create_transaction(
        db,
        user_id,
        CreateTransactionRequest(
            type=type_,
            amount=signal.parsed_amount,
            account_id=data.account_id,
            category_id=data.category_id,
            description=data.description or signal.raw_text[:255],
            transaction_date=signal.detected_at.date(),
            source=TransactionSource.detected,
        ),
    )
    signal.status = SignalStatus.confirmed
    db.commit()
    return transaction


def confirm_as_transfer(db: Session, user_id: uuid.UUID, signal_id: uuid.UUID, data: ConfirmAsTransferRequest):
    signal = get_signal_or_404(db, user_id, signal_id)
    if signal.status != SignalStatus.matched or signal.paired_signal_id is None:
        raise bad_request("This signal is not paired with a matching signal")

    paired = get_signal_or_404(db, user_id, signal.paired_signal_id)

    transfer = create_transfer(
        db,
        user_id,
        CreateTransferRequest(
            from_account_id=data.from_account_id,
            to_account_id=data.to_account_id,
            amount=signal.parsed_amount,
            description=data.description,
            transfer_date=signal.detected_at.date(),
        ),
    )
    signal.status = SignalStatus.confirmed
    paired.status = SignalStatus.confirmed
    db.commit()
    return transfer


def dismiss_signal(db: Session, user_id: uuid.UUID, signal_id: uuid.UUID) -> None:
    signal = get_signal_or_404(db, user_id, signal_id)
    signal.status = SignalStatus.dismissed

    if signal.paired_signal_id is not None:
        paired = db.get(DetectedSignal, signal.paired_signal_id)
        if paired is not None and paired.status == SignalStatus.matched:
            # Unpair rather than dismissing the other side outright -- it
            # may still be a valid standalone transaction even if this one
            # turned out to be a false-positive match.
            paired.status = SignalStatus.unmatched
            paired.paired_signal_id = None
        signal.paired_signal_id = None

    db.commit()
