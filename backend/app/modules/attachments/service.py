import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, not_found
from app.modules.attachments.models import Attachment, AttachmentOwnerType
from app.modules.attachments.storage_provider import build_storage_key, get_storage_provider
from app.modules.loans.models import LoanRepayment
from app.modules.transactions.models import Transaction

ALLOWED_MIME_TYPES = {"image/jpeg", "image/png", "image/webp"}
MAX_SIZE_BYTES = 8 * 1024 * 1024


def _assert_owner_belongs_to_user(db: Session, user_id: uuid.UUID, owner_type: AttachmentOwnerType, owner_id: uuid.UUID) -> None:
    if owner_type == AttachmentOwnerType.transaction:
        exists = db.scalar(select(Transaction.id).where(Transaction.id == owner_id, Transaction.user_id == user_id))
    else:
        exists = db.scalar(
            select(LoanRepayment.id).where(LoanRepayment.id == owner_id, LoanRepayment.user_id == user_id)
        )
    if exists is None:
        raise not_found(owner_type.value.replace("_", " ").title())


def upload_attachment(
    db: Session,
    user_id: uuid.UUID,
    owner_type: AttachmentOwnerType,
    owner_id: uuid.UUID,
    filename: str,
    mime_type: str,
    data: bytes,
) -> Attachment:
    if mime_type not in ALLOWED_MIME_TYPES:
        raise bad_request(f"Unsupported file type '{mime_type}'. Allowed: {', '.join(sorted(ALLOWED_MIME_TYPES))}")
    if len(data) > MAX_SIZE_BYTES:
        raise bad_request(f"File exceeds the {MAX_SIZE_BYTES // (1024 * 1024)}MB limit")

    _assert_owner_belongs_to_user(db, user_id, owner_type, owner_id)

    storage_key = build_storage_key(user_id, filename)
    get_storage_provider().put(storage_key, data, mime_type)

    attachment = Attachment(
        user_id=user_id,
        owner_type=owner_type,
        owner_id=owner_id,
        storage_key=storage_key,
        original_filename=filename,
        mime_type=mime_type,
        size_bytes=len(data),
    )
    db.add(attachment)
    db.commit()
    return attachment


def list_attachments(
    db: Session, user_id: uuid.UUID, owner_type: AttachmentOwnerType, owner_id: uuid.UUID
) -> list[Attachment]:
    stmt = select(Attachment).where(
        Attachment.user_id == user_id, Attachment.owner_type == owner_type, Attachment.owner_id == owner_id
    )
    return list(db.scalars(stmt))


def get_attachment_or_404(db: Session, user_id: uuid.UUID, attachment_id: uuid.UUID) -> Attachment:
    attachment = db.scalar(select(Attachment).where(Attachment.id == attachment_id, Attachment.user_id == user_id))
    if attachment is None:
        raise not_found("Attachment")
    return attachment


def get_attachment_content(db: Session, user_id: uuid.UUID, attachment_id: uuid.UUID) -> tuple[bytes, str]:
    attachment = get_attachment_or_404(db, user_id, attachment_id)
    data = get_storage_provider().get(attachment.storage_key)
    return data, attachment.mime_type


def delete_attachment(db: Session, user_id: uuid.UUID, attachment_id: uuid.UUID) -> None:
    attachment = get_attachment_or_404(db, user_id, attachment_id)
    get_storage_provider().delete(attachment.storage_key)
    db.delete(attachment)
    db.commit()
