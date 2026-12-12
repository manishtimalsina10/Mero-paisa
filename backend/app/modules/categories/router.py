import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.categories import service
from app.modules.categories.models import CategoryKind
from app.modules.categories.schemas import CategoryOut, CreateCategoryRequest, UpdateCategoryRequest

router = APIRouter(prefix="/categories", tags=["categories"])


@router.get("", response_model=list[CategoryOut])
def list_categories(
    current_user: CurrentUser,
    db: DbSession,
    kind: CategoryKind | None = None,
    include_archived: bool = False,
):
    return service.list_categories(db, current_user.id, kind, include_archived)


@router.post("", response_model=CategoryOut, status_code=201)
def create_category(data: CreateCategoryRequest, current_user: CurrentUser, db: DbSession):
    return service.create_category(db, current_user.id, data)


@router.patch("/{category_id}", response_model=CategoryOut)
def update_category(category_id: uuid.UUID, data: UpdateCategoryRequest, current_user: CurrentUser, db: DbSession):
    return service.update_category(db, current_user.id, category_id, data)


@router.post("/{category_id}/archive", response_model=CategoryOut)
def archive_category(category_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.archive_category(db, current_user.id, category_id)
