import enum
import uuid
from datetime import datetime

from sqlalchemy import DateTime, Enum, ForeignKey, Index, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin, UUIDPKMixin


class MessagingPlatform(str, enum.Enum):
    viber = "viber"
    whatsapp = "whatsapp"


class LinkedMessagingAccount(UUIDPKMixin, TimestampMixin, Base):
    """One row per (platform, platform_user_id) a Mero Paisa user has linked,
    so an incoming bot message can be mapped back to a real account without
    the user ever typing an email/password in the chat."""

    __tablename__ = "linked_messaging_accounts"
    __table_args__ = (Index("ix_linked_messaging_platform_user", "platform", "platform_user_id", unique=True),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    platform: Mapped[MessagingPlatform] = mapped_column(
        Enum(MessagingPlatform, name="messaging_platform_enum"), nullable=False
    )
    platform_user_id: Mapped[str] = mapped_column(String(100), nullable=False)

    # A transaction the bot proposed from the user's last message, awaiting a
    # yes/no reply before it's actually saved -- not a full table of its own
    # since only one draft is ever pending per linked account at a time.
    pending_draft: Mapped[dict | None] = mapped_column(JSONB, nullable=True)
    pending_draft_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class MessagingLinkCode(UUIDPKMixin, Base):
    """Short-lived code a logged-in user generates in-app and then sends as a
    message to the bot, to prove the chat account belongs to them."""

    __tablename__ = "messaging_link_codes"

    user_id: Mapped[uuid.UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    code: Mapped[str] = mapped_column(String(10), unique=True, nullable=False, index=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
