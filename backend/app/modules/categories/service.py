import uuid

from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, not_found
from app.modules.categories.models import Category, CategoryKind
from app.modules.categories.schemas import CreateCategoryRequest, UpdateCategoryRequest


def list_categories(
    db: Session, user_id: uuid.UUID, kind: CategoryKind | None, include_archived: bool
) -> list[Category]:
    stmt = select(Category).where(or_(Category.user_id == user_id, Category.user_id.is_(None)))
    if kind is not None:
        stmt = stmt.where(Category.kind == kind)
    if not include_archived:
        stmt = stmt.where(Category.is_archived.is_(False))
    stmt = stmt.order_by(Category.is_system.desc(), Category.name)
    return list(db.scalars(stmt))


def get_category_or_404(db: Session, user_id: uuid.UUID, category_id: uuid.UUID) -> Category:
    category = db.scalar(
        select(Category).where(
            Category.id == category_id, or_(Category.user_id == user_id, Category.user_id.is_(None))
        )
    )
    if category is None:
        raise not_found("Category")
    return category


def create_category(db: Session, user_id: uuid.UUID, data: CreateCategoryRequest) -> Category:
    category = Category(
        user_id=user_id,
        name=data.name,
        kind=data.kind,
        icon=data.icon,
        color=data.color,
        is_system=False,
    )
    db.add(category)
    db.commit()
    return category


def _assert_editable(category: Category) -> None:
    if category.is_system or category.user_id is None:
        raise bad_request("System categories cannot be modified")


def update_category(
    db: Session, user_id: uuid.UUID, category_id: uuid.UUID, data: UpdateCategoryRequest
) -> Category:
    category = get_category_or_404(db, user_id, category_id)
    _assert_editable(category)
    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(category, field, value)
    if updates:
        db.add(category)
        db.commit()
    return category


def archive_category(db: Session, user_id: uuid.UUID, category_id: uuid.UUID) -> Category:
    category = get_category_or_404(db, user_id, category_id)
    _assert_editable(category)
    category.is_archived = True
    db.add(category)
    db.commit()
    return category
