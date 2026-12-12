import uuid
from decimal import Decimal

from pydantic import BaseModel, Field, model_validator

from app.modules.budgets.models import BudgetScope


class CreateBudgetRequest(BaseModel):
    scope: BudgetScope
    category_id: uuid.UUID | None = None
    period_month: int = Field(ge=1, le=12)
    period_year: int = Field(ge=2000, le=2100)
    amount_limit: Decimal = Field(gt=0)

    @model_validator(mode="after")
    def category_required_for_category_scope(self) -> "CreateBudgetRequest":
        if self.scope == BudgetScope.category and self.category_id is None:
            raise ValueError("category_id is required when scope is 'category'")
        if self.scope == BudgetScope.overall and self.category_id is not None:
            raise ValueError("category_id must be omitted when scope is 'overall'")
        return self


class UpdateBudgetRequest(BaseModel):
    amount_limit: Decimal = Field(gt=0)


class BudgetOut(BaseModel):
    id: uuid.UUID
    scope: BudgetScope
    category_id: uuid.UUID | None
    period_month: int
    period_year: int
    amount_limit: Decimal

    model_config = {"from_attributes": True}


class BudgetSummaryItem(BaseModel):
    budget: BudgetOut
    spent: Decimal
    remaining: Decimal
    utilization_pct: Decimal
