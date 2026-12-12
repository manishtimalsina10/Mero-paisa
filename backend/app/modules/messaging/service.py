import random
import re
import string
import uuid
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.modules.accounts.service import list_accounts
from app.modules.categories.models import CategoryKind
from app.modules.categories.service import list_categories
from app.modules.messaging.models import LinkedMessagingAccount, MessagingLinkCode, MessagingPlatform
from app.modules.transactions.models import TransactionSource, TransactionType
from app.modules.transactions.schemas import CreateTransactionRequest
from app.modules.transactions.service import create_transaction
from app.modules.voice.nlu_parser import parse_transcript

LINK_CODE_TTL_MINUTES = 15
CONFIRM_WORDS = {"yes", "y", "ok", "okay", "confirm", "ho", "sure", "haneu", "thik", "thik chha"}
CANCEL_WORDS = {"no", "n", "cancel", "haina", "ruko"}


def generate_link_code(db: Session, user_id: uuid.UUID) -> tuple[str, int]:
    code = "".join(random.choices(string.ascii_uppercase + string.digits, k=6))
    now = datetime.now(timezone.utc)
    db.add(
        MessagingLinkCode(
            user_id=user_id,
            code=code,
            expires_at=now + timedelta(minutes=LINK_CODE_TTL_MINUTES),
            created_at=now,
        )
    )
    db.commit()
    return code, LINK_CODE_TTL_MINUTES


def _find_linked_account(
    db: Session, platform: MessagingPlatform, platform_user_id: str
) -> LinkedMessagingAccount | None:
    return db.scalar(
        select(LinkedMessagingAccount).where(
            LinkedMessagingAccount.platform == platform,
            LinkedMessagingAccount.platform_user_id == platform_user_id,
        )
    )


def _try_link(db: Session, platform: MessagingPlatform, platform_user_id: str, text: str) -> str | None:
    """If `text` is a valid, unused, unexpired link code, links it to
    `platform_user_id` and returns a success message; otherwise None, so the
    caller falls through to treating the message as a transaction/reply."""
    candidate = text.strip().upper()
    if not re.fullmatch(r"[A-Z0-9]{6}", candidate):
        return None

    link_code = db.scalar(
        select(MessagingLinkCode).where(MessagingLinkCode.code == candidate, MessagingLinkCode.used_at.is_(None))
    )
    if link_code is None or link_code.expires_at < datetime.now(timezone.utc):
        return None

    link_code.used_at = datetime.now(timezone.utc)
    existing = _find_linked_account(db, platform, platform_user_id)
    if existing is not None:
        existing.user_id = link_code.user_id
    else:
        db.add(LinkedMessagingAccount(user_id=link_code.user_id, platform=platform, platform_user_id=platform_user_id))
    db.commit()
    return 'Linked! You can now log a transaction just by texting me, e.g. "50 ko chiya".'


def handle_incoming_message(db: Session, platform: MessagingPlatform, platform_user_id: str, text: str) -> str:
    link_message = _try_link(db, platform, platform_user_id, text)
    if link_message is not None:
        return link_message

    linked = _find_linked_account(db, platform, platform_user_id)
    if linked is None:
        return (
            'I don\'t recognize this number yet. Open Mero Paisa, go to Settings, tap '
            '"Connect Viber/WhatsApp" to get a linking code, then send that code to me.'
        )

    normalized = text.strip().lower()
    if linked.pending_draft is not None:
        if normalized in CONFIRM_WORDS:
            return _save_pending_draft(db, linked)
        if normalized in CANCEL_WORDS:
            linked.pending_draft = None
            linked.pending_draft_at = None
            db.commit()
            return "Cancelled."
        # Anything else while a draft is pending is treated as a fresh
        # message (replacing the old, unconfirmed draft) rather than an
        # invalid reply -- falls through to parsing below.

    parsed = parse_transcript(text)
    if parsed.amount is None or parsed.type is None:
        return 'I couldn\'t understand that. Try something like "50 ko chiya" or "received 500 from Rabin".'

    linked.pending_draft = {
        "type": parsed.type,
        "amount": str(parsed.amount),
        "category_suggestion": parsed.category_suggestion,
        "transaction_date": parsed.transaction_date.isoformat(),
        "raw_text": text[:255],
    }
    linked.pending_draft_at = datetime.now(timezone.utc)
    db.commit()

    category_label = parsed.category_suggestion or "Uncategorized"
    return (
        f"{parsed.type.capitalize()} of Rs. {parsed.amount} ({category_label}) on "
        f"{parsed.transaction_date.isoformat()} -- reply YES to save, NO to cancel."
    )


def _save_pending_draft(db: Session, linked: LinkedMessagingAccount) -> str:
    draft = linked.pending_draft
    linked.pending_draft = None
    linked.pending_draft_at = None

    accounts = list_accounts(db, linked.user_id, include_archived=False)
    if not accounts:
        db.commit()
        return "You don't have any accounts yet -- add one in the app first, then try again."
    account = accounts[0]

    type_ = TransactionType(draft["type"])
    kind = CategoryKind.expense if type_ == TransactionType.expense else CategoryKind.income
    categories = list_categories(db, linked.user_id, kind, include_archived=False)
    category_suggestion = draft.get("category_suggestion")
    category = None
    if category_suggestion:
        category = next((c for c in categories if c.name.lower() == category_suggestion.lower()), None)
    if category is None and categories:
        category = categories[0]
    if category is None:
        db.commit()
        return f"You don't have any {kind.value} categories yet -- add one in the app first, then try again."

    create_transaction(
        db,
        linked.user_id,
        CreateTransactionRequest(
            type=type_,
            amount=Decimal(draft["amount"]),
            account_id=account.id,
            category_id=category.id,
            description=draft.get("raw_text"),
            transaction_date=date.fromisoformat(draft["transaction_date"]),
            source=TransactionSource.voice,
        ),
    )
    db.commit()
    return f"Saved: Rs. {draft['amount']} {type_.value} ({category.name})."
