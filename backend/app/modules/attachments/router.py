import uuid

from fastapi import APIRouter, File, Form, Response, UploadFile

from app.core.dependencies import CurrentUser, DbSession
from app.modules.attachments import service
from app.modules.attachments.models import AttachmentOwnerType
from app.modules.attachments.schemas import AttachmentOut

router = APIRouter(prefix="/attachments", tags=["attachments"])


@router.get("", response_model=list[AttachmentOut])
def list_attachments(
    owner_type: AttachmentOwnerType, owner_id: uuid.UUID, current_user: CurrentUser, db: DbSession
):
    return service.list_attachments(db, current_user.id, owner_type, owner_id)


@router.post("", response_model=AttachmentOut, status_code=201)
async def upload_attachment(
    current_user: CurrentUser,
    db: DbSession,
    owner_type: AttachmentOwnerType = Form(...),
    owner_id: uuid.UUID = Form(...),
    file: UploadFile = File(...),
):
    data = await file.read()
    return service.upload_attachment(
        db, current_user.id, owner_type, owner_id, file.filename or "upload", file.content_type or "", data
    )


@router.get("/{attachment_id}", response_model=AttachmentOut)
def get_attachment(attachment_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_attachment_or_404(db, current_user.id, attachment_id)


@router.get("/{attachment_id}/content")
def get_attachment_content(attachment_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    data, mime_type = service.get_attachment_content(db, current_user.id, attachment_id)
    return Response(content=data, media_type=mime_type)


@router.delete("/{attachment_id}", status_code=204)
def delete_attachment(attachment_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    service.delete_attachment(db, current_user.id, attachment_id)
