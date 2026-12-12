"""Seeds the system-wide default categories (user_id=NULL, is_system=True).

Run once per environment after migrating: `python -m app.db.seed_defaults`.
Idempotent -- safe to run again; existing system categories are left alone.
"""

from sqlalchemy import select

from app.db.session import SessionLocal
from app.modules.auth import models as _auth_models  # noqa: F401  (registers `users` table for the FK below)
from app.modules.categories.models import Category, CategoryKind

DEFAULT_INCOME_CATEGORIES = ["Salary", "Business", "Freelancing", "Investment", "Gift", "Other"]
DEFAULT_EXPENSE_CATEGORIES = [
    "Food",
    "Transportation",
    "Shopping",
    "Rent",
    "Bills",
    "Health",
    "Education",
    "Entertainment",
    "Travel",
    "Other",
]


def seed_default_categories() -> None:
    db = SessionLocal()
    try:
        existing_names = {
            (row.name, row.kind)
            for row in db.scalars(select(Category).where(Category.is_system.is_(True)))
        }

        to_add = []
        for name in DEFAULT_INCOME_CATEGORIES:
            if (name, CategoryKind.income) not in existing_names:
                to_add.append(Category(user_id=None, name=name, kind=CategoryKind.income, is_system=True))
        for name in DEFAULT_EXPENSE_CATEGORIES:
            if (name, CategoryKind.expense) not in existing_names:
                to_add.append(Category(user_id=None, name=name, kind=CategoryKind.expense, is_system=True))

        if to_add:
            db.add_all(to_add)
            db.commit()
        print(f"Seeded {len(to_add)} default categories ({len(existing_names)} already present).")
    finally:
        db.close()


if __name__ == "__main__":
    seed_default_categories()
