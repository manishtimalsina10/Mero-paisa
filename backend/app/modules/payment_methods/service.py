import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import not_found
from app.modules.payment_methods.models import PaymentMethod
from app.modules.payment_methods.schemas import CreatePaymentMethodRequest, UpdatePaymentMethodRequest


def list_payment_methods(db: Session, user_id: uuid.UUID) -> list[PaymentMethod]:
    stmt = select(PaymentMethod).where(PaymentMethod.user_id == user_id).order_by(PaymentMethod.created_at)
    return list(db.scalars(stmt))


def create_payment_method(db: Session, user_id: uuid.UUID, data: CreatePaymentMethodRequest) -> PaymentMethod:
    method = PaymentMethod(user_id=user_id, name=data.name, is_default=data.is_default)
    db.add(method)
    db.commit()
    return method


def update_payment_method(
    db: Session, user_id: uuid.UUID, method_id: uuid.UUID, data: UpdatePaymentMethodRequest
) -> PaymentMethod:
    method = db.scalar(select(PaymentMethod).where(PaymentMethod.id == method_id, PaymentMethod.user_id == user_id))
    if method is None:
        raise not_found("Payment method")
    updates = data.model_dump(exclude_unset=True)
    for field, value in updates.items():
        setattr(method, field, value)
    if updates:
        db.add(method)
        db.commit()
    return method
