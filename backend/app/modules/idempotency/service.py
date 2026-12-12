import uuid
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.modules.idempotency.models import IdempotencyKey


def get_cached_response(db: Session, user_id: uuid.UUID, scope: str, key: str) -> dict[str, Any] | None:
    row = db.scalar(
        select(IdempotencyKey).where(
            IdempotencyKey.user_id == user_id, IdempotencyKey.scope == scope, IdempotencyKey.key == key
        )
    )
    if row is None:
        return None
    return {"status": row.response_status, "body": row.response_body}


def store_response(
    db: Session, user_id: uuid.UUID, scope: str, key: str, status: int, body: dict[str, Any]
) -> None:
    db.add(
        IdempotencyKey(
            user_id=user_id, scope=scope, key=key, response_status=status, response_body=body
        )
    )
    db.commit()
