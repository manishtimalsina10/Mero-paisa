import uuid

from pydantic import BaseModel

from app.modules.notifications.models import NotificationType


class NotificationOut(BaseModel):
    id: uuid.UUID
    type: NotificationType
    title: str
    body: str
    is_read: bool
    related_entity_type: str | None
    related_entity_id: uuid.UUID | None

    model_config = {"from_attributes": True}
