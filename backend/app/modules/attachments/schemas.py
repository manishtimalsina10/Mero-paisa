import uuid

from pydantic import BaseModel

from app.modules.attachments.models import AttachmentOwnerType


class AttachmentOut(BaseModel):
    id: uuid.UUID
    owner_type: AttachmentOwnerType
    owner_id: uuid.UUID
    original_filename: str
    mime_type: str
    size_bytes: int

    model_config = {"from_attributes": True}
