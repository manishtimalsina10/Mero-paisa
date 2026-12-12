import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.modules.notifications.models import Notification, NotificationType


def list_notifications(db: Session, user_id: uuid.UUID, unread_only: bool) -> list[Notification]:
    stmt = select(Notification).where(Notification.user_id == user_id)
    if unread_only:
        stmt = stmt.where(Notification.is_read.is_(False))
    stmt = stmt.order_by(Notification.created_at.desc())
    return list(db.scalars(stmt))


def mark_read(db: Session, user_id: uuid.UUID, notification_id: uuid.UUID) -> None:
    notification = db.scalar(
        select(Notification).where(Notification.id == notification_id, Notification.user_id == user_id)
    )
    if notification is not None and not notification.is_read:
        notification.is_read = True
        db.add(notification)
        db.commit()


def _already_notified(db: Session, user_id: uuid.UUID, type_: NotificationType, related_entity_id: uuid.UUID) -> bool:
    existing = db.scalar(
        select(Notification).where(
            Notification.user_id == user_id,
            Notification.type == type_,
            Notification.related_entity_id == related_entity_id,
        )
    )
    return existing is not None


def notify_budget_threshold(db: Session, user_id: uuid.UUID, budget_id: uuid.UUID, threshold: int) -> None:
    type_ = NotificationType.budget_100 if threshold >= 100 else NotificationType.budget_80
    if _already_notified(db, user_id, type_, budget_id):
        return

    title = "Budget limit reached" if threshold >= 100 else "Budget nearing its limit"
    body = (
        "You've used 100% of this budget for the period."
        if threshold >= 100
        else "You've used 80% of this budget for the period."
    )
    db.add(
        Notification(
            user_id=user_id,
            type=type_,
            title=title,
            body=body,
            related_entity_type="budget",
            related_entity_id=budget_id,
        )
    )
    db.commit()


def notify_loan_due(db: Session, user_id: uuid.UUID, loan_id: uuid.UUID, counterparty_name: str) -> None:
    if _already_notified(db, user_id, NotificationType.loan_due, loan_id):
        return
    db.add(
        Notification(
            user_id=user_id,
            type=NotificationType.loan_due,
            title="Loan due",
            body=f"A loan with {counterparty_name} is due.",
            related_entity_type="loan",
            related_entity_id=loan_id,
        )
    )
    db.commit()
