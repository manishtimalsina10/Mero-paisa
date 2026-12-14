import enum
import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import DateTime, Enum, ForeignKey, Index, Numeric, String, Text
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin, UUIDPKMixin


class SignalSource(str, enum.Enum):
    sms = "sms"
    notification = "notification"


class SignalDirection(str, enum.Enum):
    debit = "debit"
    credit = "credit"


class SignalStatus(str, enum.Enum):
    # No matching opposite-direction signal was found within the
    # correlation window -- offered as a plain income/expense suggestion.
    unmatched = "unmatched"
    # Paired with another signal (opposite direction, same amount, within
    # the window) -- offered as a single transfer suggestion instead of two
    # separate income/expense suggestions, e.g. a bank debit SMS and the
    # eSewa credit notification for the same top-up.
    matched = "matched"
    confirmed = "confirmed"
    dismissed = "dismissed"


class DetectedSignal(UUIDPKMixin, TimestampMixin, Base):
    """A raw bank/wallet SMS or notification captured on the user's device,
    held for review before it becomes a real transaction -- nothing here
    ever touches an account balance on its own."""

    __tablename__ = "detected_signals"
    __table_args__ = (Index("ix_detected_signals_user_status", "user_id", "status"),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    source: Mapped[SignalSource] = mapped_column(Enum(SignalSource, name="signal_source_enum"), nullable=False)
    sender_identifier: Mapped[str] = mapped_column(String(255), nullable=False)
    raw_text: Mapped[str] = mapped_column(Text, nullable=False)
    detected_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)

    parsed_amount: Mapped[Decimal | None] = mapped_column(Numeric(14, 2), nullable=True)
    parsed_direction: Mapped[SignalDirection | None] = mapped_column(
        Enum(SignalDirection, name="signal_direction_enum"), nullable=True
    )
    parsed_account_hint: Mapped[str | None] = mapped_column(String(50), nullable=True)

    status: Mapped[SignalStatus] = mapped_column(
        Enum(SignalStatus, name="signal_status_enum"), nullable=False, default=SignalStatus.unmatched
    )
    paired_signal_id: Mapped[uuid.UUID | None] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("detected_signals.id", ondelete="SET NULL"), nullable=True
    )
