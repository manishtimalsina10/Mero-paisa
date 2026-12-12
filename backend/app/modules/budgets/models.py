import enum
import uuid
from decimal import Decimal

from sqlalchemy import CheckConstraint, Enum, ForeignKey, Numeric, SmallInteger, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base, TimestampMixin, UUIDPKMixin


class BudgetScope(str, enum.Enum):
    overall = "overall"
    category = "category"


class Budget(UUIDPKMixin, TimestampMixin, Base):
    __tablename__ = "budgets"
    __table_args__ = (
        UniqueConstraint(
            "user_id", "scope", "category_id", "period_month", "period_year", name="uq_budget_period"
        ),
        CheckConstraint("amount_limit > 0", name="amount_limit_positive"),
        CheckConstraint("period_month between 1 and 12", name="period_month_valid"),
    )

    user_id: Mapped[uuid.UUID] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    scope: Mapped[BudgetScope] = mapped_column(Enum(BudgetScope, name="budget_scope_enum"), nullable=False)
    category_id: Mapped[uuid.UUID | None] = mapped_column(
        PG_UUID(as_uuid=True), ForeignKey("categories.id", ondelete="CASCADE"), nullable=True
    )
    period_month: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    period_year: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    amount_limit: Mapped[Decimal] = mapped_column(Numeric(14, 2), nullable=False)
