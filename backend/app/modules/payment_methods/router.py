import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession
from app.modules.payment_methods import service
from app.modules.payment_methods.schemas import (
    CreatePaymentMethodRequest,
    PaymentMethodOut,
    UpdatePaymentMethodRequest,
)

router = APIRouter(prefix="/payment-methods", tags=["payment-methods"])


@router.get("", response_model=list[PaymentMethodOut])
def list_payment_methods(current_user: CurrentUser, db: DbSession):
    return service.list_payment_methods(db, current_user.id)


@router.post("", response_model=PaymentMethodOut, status_code=201)
def create_payment_method(data: CreatePaymentMethodRequest, current_user: CurrentUser, db: DbSession):
    return service.create_payment_method(db, current_user.id, data)


@router.patch("/{method_id}", response_model=PaymentMethodOut)
def update_payment_method(
    method_id: uuid.UUID, data: UpdatePaymentMethodRequest, current_user: CurrentUser, db: DbSession
):
    return service.update_payment_method(db, current_user.id, method_id, data)
