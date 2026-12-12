from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.auth.schemas import UserOut
from app.modules.users.schemas import UpdatePreferencesRequest, UpdateProfileRequest

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me", response_model=UserOut)
def get_me(current_user: CurrentUser):
    return current_user


@router.patch("/me", response_model=UserOut)
def update_me(data: UpdateProfileRequest, current_user: CurrentUser, db: DbSession):
    if data.full_name is not None:
        current_user.full_name = data.full_name
        db.add(current_user)
        db.commit()
    return current_user


@router.patch("/me/preferences", response_model=UserOut)
def update_preferences(data: UpdatePreferencesRequest, current_user: CurrentUser, db: DbSession):
    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(current_user, field, value)
    if updates:
        db.add(current_user)
        db.commit()
    return current_user
