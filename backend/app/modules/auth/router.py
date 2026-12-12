from fastapi import APIRouter, Request, status

from app.core.dependencies import CurrentUser, DbSession
from app.core.rate_limit import limiter
from app.modules.auth import service
from app.modules.auth.schemas import (
    ForgotPasswordRequest,
    LoginRequest,
    LogoutRequest,
    RefreshRequest,
    RegisterRequest,
    ResendVerificationRequest,
    ResetPasswordRequest,
    TokenPair,
    UserOut,
    VerifyEmailRequest,
)

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
@limiter.limit("5/minute")
def register(request: Request, data: RegisterRequest, db: DbSession):
    user, _verification_token = service.register_user(db, data)
    # NOTE: in production, _verification_token is emailed, never returned in the response.
    return user


@router.post("/login", response_model=TokenPair)
@limiter.limit("10/minute")
def login(request: Request, data: LoginRequest, db: DbSession):
    user = service.authenticate_user(db, data.email, data.password)
    access_token, refresh_token = service.issue_token_pair(db, user)
    return TokenPair(access_token=access_token, refresh_token=refresh_token)


@router.post("/refresh", response_model=TokenPair)
def refresh(data: RefreshRequest, db: DbSession):
    access_token, refresh_token = service.rotate_refresh_token(db, data.refresh_token)
    return TokenPair(access_token=access_token, refresh_token=refresh_token)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
def logout(data: LogoutRequest, db: DbSession):
    service.revoke_refresh_token(db, data.refresh_token)


@router.post("/verify-email", status_code=status.HTTP_204_NO_CONTENT)
def verify_email(data: VerifyEmailRequest, db: DbSession):
    service.verify_email(db, data.token)


@router.post("/resend-verification", status_code=status.HTTP_204_NO_CONTENT)
def resend_verification(data: ResendVerificationRequest, db: DbSession):
    service.create_email_verification_token(db, data.email)
    # Raw token (if any) would be emailed here; response is always 204 either way.


@router.post("/forgot-password", status_code=status.HTTP_204_NO_CONTENT)
@limiter.limit("5/minute")
def forgot_password(request: Request, data: ForgotPasswordRequest, db: DbSession):
    service.create_password_reset_token(db, data.email)
    # Raw token (if any) would be emailed here; response is always 204 either way.


@router.post("/reset-password", status_code=status.HTTP_204_NO_CONTENT)
@limiter.limit("5/minute")
def reset_password(request: Request, data: ResetPasswordRequest, db: DbSession):
    service.reset_password(db, data.token, data.new_password)


@router.delete("/account", status_code=status.HTTP_204_NO_CONTENT)
def delete_account(db: DbSession, current_user: CurrentUser):
    service.delete_account(db, current_user)
