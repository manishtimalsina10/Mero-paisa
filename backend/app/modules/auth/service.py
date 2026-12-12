from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.exceptions import bad_request, conflict, unauthorized
from app.core.security import (
    create_access_token,
    generate_opaque_token,
    hash_opaque_token,
    hash_password,
    refresh_token_expiry,
    verify_password,
)
from app.modules.auth.models import EmailVerificationToken, PasswordResetToken, RefreshToken, User
from app.modules.auth.schemas import RegisterRequest


def register_user(db: Session, data: RegisterRequest) -> tuple[User, str]:
    existing = db.scalar(select(User).where(User.email == data.email))
    if existing is not None:
        raise conflict("An account with this email already exists")

    user = User(
        email=data.email,
        password_hash=hash_password(data.password),
        full_name=data.full_name,
    )
    db.add(user)
    db.flush()

    raw_token = generate_opaque_token()
    verification = EmailVerificationToken(
        user_id=user.id,
        token_hash=hash_opaque_token(raw_token),
        expires_at=refresh_token_expiry(),
        created_at=datetime.now(timezone.utc),
    )
    db.add(verification)
    db.commit()
    return user, raw_token


def authenticate_user(db: Session, email: str, password: str) -> User:
    user = db.scalar(select(User).where(User.email == email))
    if user is None or not verify_password(password, user.password_hash):
        raise unauthorized("Incorrect email or password")
    if not user.is_active:
        raise unauthorized("This account has been deactivated")
    return user


def issue_token_pair(db: Session, user: User) -> tuple[str, str]:
    access_token = create_access_token(user.id)
    raw_refresh = generate_opaque_token()
    refresh_row = RefreshToken(
        user_id=user.id,
        token_hash=hash_opaque_token(raw_refresh),
        expires_at=refresh_token_expiry(),
        created_at=datetime.now(timezone.utc),
    )
    db.add(refresh_row)
    db.commit()
    return access_token, raw_refresh


def rotate_refresh_token(db: Session, raw_refresh_token: str) -> tuple[str, str]:
    token_hash = hash_opaque_token(raw_refresh_token)
    row = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == token_hash))
    now = datetime.now(timezone.utc)
    if row is None or row.revoked_at is not None or row.expires_at < now:
        raise unauthorized("Refresh token is invalid or expired")

    user = db.get(User, row.user_id)
    if user is None or not user.is_active:
        raise unauthorized("Account is not available")

    row.revoked_at = now
    db.add(row)
    return issue_token_pair(db, user)


def revoke_refresh_token(db: Session, raw_refresh_token: str) -> None:
    token_hash = hash_opaque_token(raw_refresh_token)
    row = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == token_hash))
    if row is not None and row.revoked_at is None:
        row.revoked_at = datetime.now(timezone.utc)
        db.add(row)
        db.commit()


def verify_email(db: Session, raw_token: str) -> None:
    token_hash = hash_opaque_token(raw_token)
    row = db.scalar(select(EmailVerificationToken).where(EmailVerificationToken.token_hash == token_hash))
    now = datetime.now(timezone.utc)
    if row is None or row.used_at is not None or row.expires_at < now:
        raise bad_request("Verification link is invalid or expired")

    user = db.get(User, row.user_id)
    if user is None:
        raise bad_request("Verification link is invalid or expired")

    user.is_email_verified = True
    row.used_at = now
    db.add_all([user, row])
    db.commit()


def create_email_verification_token(db: Session, email: str) -> str | None:
    """Returns the raw token to email, or None if no such account (caller must not leak which)."""
    user = db.scalar(select(User).where(User.email == email))
    if user is None or user.is_email_verified:
        return None

    raw_token = generate_opaque_token()
    row = EmailVerificationToken(
        user_id=user.id,
        token_hash=hash_opaque_token(raw_token),
        expires_at=refresh_token_expiry(),
        created_at=datetime.now(timezone.utc),
    )
    db.add(row)
    db.commit()
    return raw_token


def create_password_reset_token(db: Session, email: str) -> str | None:
    """Returns the raw token to email, or None if no such account (caller must not leak which)."""
    user = db.scalar(select(User).where(User.email == email))
    if user is None:
        return None

    raw_token = generate_opaque_token()
    row = PasswordResetToken(
        user_id=user.id,
        token_hash=hash_opaque_token(raw_token),
        expires_at=refresh_token_expiry(),
        created_at=datetime.now(timezone.utc),
    )
    db.add(row)
    db.commit()
    return raw_token


def reset_password(db: Session, raw_token: str, new_password: str) -> None:
    token_hash = hash_opaque_token(raw_token)
    row = db.scalar(select(PasswordResetToken).where(PasswordResetToken.token_hash == token_hash))
    now = datetime.now(timezone.utc)
    if row is None or row.used_at is not None or row.expires_at < now:
        raise bad_request("Reset link is invalid or expired")

    user = db.get(User, row.user_id)
    if user is None:
        raise bad_request("Reset link is invalid or expired")

    user.password_hash = hash_password(new_password)
    row.used_at = now
    db.add_all([user, row])
    db.commit()


def delete_account(db: Session, user: User) -> None:
    db.delete(user)
    db.commit()
