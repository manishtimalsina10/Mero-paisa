import uuid
from decimal import Decimal

from sqlalchemy import select

from app.db.session import SessionLocal
from app.modules.accounts.models import Account, AccountType
from app.modules.auth.models import User
from app.modules.categories.models import Category, CategoryKind
from app.modules.messaging.models import LinkedMessagingAccount, MessagingPlatform
from app.modules.messaging.service import handle_incoming_message
from app.modules.transactions.models import Transaction


def _get_user_id(email: str) -> uuid.UUID:
    db = SessionLocal()
    try:
        user = db.scalar(select(User).where(User.email == email))
        return user.id
    finally:
        db.close()


def _seed_account_and_category(user_id: uuid.UUID) -> None:
    db = SessionLocal()
    try:
        db.add(
            Account(
                user_id=user_id,
                name="Cash",
                account_type=AccountType.cash,
                opening_balance=Decimal("1000"),
                current_balance=Decimal("1000"),
            )
        )
        db.add(Category(user_id=user_id, name="Food", kind=CategoryKind.expense))
        db.commit()
    finally:
        db.close()


def test_link_code_then_text_then_confirm_creates_a_real_transaction(client, auth_headers):
    code = client.post("/messaging/link-code", headers=auth_headers).json()["code"]
    user_id = _get_user_id("user@example.com")
    _seed_account_and_category(user_id)

    db = SessionLocal()
    try:
        link_reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-1", code)
        assert "Linked" in link_reply

        linked = db.scalar(
            select(LinkedMessagingAccount).where(LinkedMessagingAccount.platform_user_id == "viber-user-1")
        )
        assert linked is not None
        assert linked.user_id == user_id

        draft_reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-1", "50 ko chiya")
        assert "reply YES to save" in draft_reply
        db.refresh(linked)
        assert linked.pending_draft is not None
        assert linked.pending_draft["amount"] == "50"

        confirm_reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-1", "yes")
        assert "Saved" in confirm_reply

        db.refresh(linked)
        assert linked.pending_draft is None

        transactions = list(db.scalars(select(Transaction).where(Transaction.user_id == user_id)))
        assert len(transactions) == 1
        assert transactions[0].amount == Decimal("50")
        assert transactions[0].type.value == "expense"
    finally:
        db.close()


def test_unrecognized_sender_gets_link_instructions(client):
    db = SessionLocal()
    try:
        reply = handle_incoming_message(db, MessagingPlatform.whatsapp, "unknown-number", "50 ko chiya")
        assert "Connect Viber/WhatsApp" in reply
    finally:
        db.close()


def test_cancel_clears_pending_draft_without_creating_a_transaction(client, auth_headers):
    code = client.post("/messaging/link-code", headers=auth_headers).json()["code"]
    user_id = _get_user_id("user@example.com")
    _seed_account_and_category(user_id)

    db = SessionLocal()
    try:
        handle_incoming_message(db, MessagingPlatform.viber, "viber-user-2", code)
        handle_incoming_message(db, MessagingPlatform.viber, "viber-user-2", "50 ko chiya")
        reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-2", "no")
        assert reply == "Cancelled."

        linked = db.scalar(
            select(LinkedMessagingAccount).where(LinkedMessagingAccount.platform_user_id == "viber-user-2")
        )
        assert linked.pending_draft is None
        assert db.scalar(select(Transaction).where(Transaction.user_id == user_id)) is None
    finally:
        db.close()


def test_invalid_code_does_not_link_and_falls_back_to_link_instructions(client):
    db = SessionLocal()
    try:
        reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-3", "ZZZZZZ")
        assert "Connect Viber/WhatsApp" in reply
    finally:
        db.close()


def test_unparseable_message_asks_to_rephrase(client, auth_headers):
    code = client.post("/messaging/link-code", headers=auth_headers).json()["code"]
    db = SessionLocal()
    try:
        handle_incoming_message(db, MessagingPlatform.viber, "viber-user-4", code)
        reply = handle_incoming_message(db, MessagingPlatform.viber, "viber-user-4", "hello there")
        assert "couldn't understand" in reply
    finally:
        db.close()
