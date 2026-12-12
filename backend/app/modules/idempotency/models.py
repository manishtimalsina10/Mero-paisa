import uuid

from sqlalchemy import ForeignKey, Index, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin, UUIDPKMixin


class IdempotencyKey(UUIDPKMixin, TimestampMixin, Base):
    """Dedup record for a client-supplied `Idempotency-Key` header.

    One row per (user, scope, key); a repeat request within the TTL returns
    the stored response instead of re-running the mutation (covers double-tap
    submits and retry-after-timeout on flaky mobile networks).
    """

    __tablename__ = "idempotency_keys"
    __table_args__ = (Index("ix_idempotency_user_scope_key", "user_id", "scope", "key", unique=True),)

    user_id: Mapped[uuid.UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    scope: Mapped[str] = mapped_column(String(50), nullable=False)
    key: Mapped[str] = mapped_column(String(255), nullable=False)
    response_body: Mapped[dict] = mapped_column(JSONB, nullable=False)
    response_status: Mapped[int] = mapped_column(nullable=False, default=201)
