import uuid

from pydantic import BaseModel, Field

from app.modules.categories.models import CategoryKind


class CreateCategoryRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    kind: CategoryKind
    icon: str | None = None
    color: str | None = Field(default=None, max_length=7)


class UpdateCategoryRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=100)
    icon: str | None = None
    color: str | None = Field(default=None, max_length=7)


class CategoryOut(BaseModel):
    id: uuid.UUID
    name: str
    kind: CategoryKind
    icon: str | None
    color: str | None
    is_system: bool
    is_archived: bool

    model_config = {"from_attributes": True}
