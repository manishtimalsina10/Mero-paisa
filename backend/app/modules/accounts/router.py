import uuid

from fastapi import APIRouter

from app.core.dependencies import CurrentUser, DbSession, Pagination
from app.modules.accounts import service
from app.modules.accounts.schemas import AccountOut, CreateAccountRequest, UpdateAccountRequest
from app.modules.transactions import service as transactions_service
from app.modules.transactions.schemas import TransactionListResponse

router = APIRouter(prefix="/accounts", tags=["accounts"])


@router.get("", response_model=list[AccountOut])
def list_accounts(current_user: CurrentUser, db: DbSession, include_archived: bool = False):
    return service.list_accounts(db, current_user.id, include_archived)


@router.post("", response_model=AccountOut, status_code=201)
def create_account(data: CreateAccountRequest, current_user: CurrentUser, db: DbSession):
    return service.create_account(db, current_user.id, data)


@router.get("/{account_id}", response_model=AccountOut)
def get_account(account_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_account_or_404(db, current_user.id, account_id)


@router.patch("/{account_id}", response_model=AccountOut)
def update_account(account_id: uuid.UUID, data: UpdateAccountRequest, current_user: CurrentUser, db: DbSession):
    return service.update_account(db, current_user.id, account_id, data)


@router.post("/{account_id}/archive", response_model=AccountOut)
def archive_account(account_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.archive_account(db, current_user.id, account_id)


@router.get("/{account_id}/transactions", response_model=TransactionListResponse)
def list_account_transactions(
    account_id: uuid.UUID, current_user: CurrentUser, db: DbSession, page: int = 1, page_size: int = 20
):
    service.get_account_or_404(db, current_user.id, account_id)
    pagination = Pagination(page=page, page_size=page_size)
    items, total = transactions_service.list_transactions(
        db, current_user.id, pagination, account_id=account_id
    )
    return TransactionListResponse(items=items, total=total, page=pagination.page, page_size=pagination.page_size)
