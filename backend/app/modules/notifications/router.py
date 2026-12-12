import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.notifications import service
from app.modules.notifications.schemas import NotificationOut

router = APIRouter(prefix="/notifications", tags=["notifications"])


@router.get("", response_model=list[NotificationOut])
def list_notifications(current_user: CurrentUser, db: DbSession, unread_only: bool = False):
    return service.list_notifications(db, current_user.id, unread_only)


@router.post("/{notification_id}/read", status_code=204)
def mark_read(notification_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    service.mark_read(db, current_user.id, notification_id)
