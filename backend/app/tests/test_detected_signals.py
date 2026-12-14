import uuid
from datetime import datetime, timedelta, timezone
from decimal import Decimal

from sqlalchemy import select

from app.db.session import SessionLocal
from app.modules.accounts.models import Account, AccountType
from app.modules.auth.models import User
from app.modules.categories.models import Category, CategoryKind
from app.modules.detected_signals.models import DetectedSignal, SignalStatus
from app.modules.transactions.models import Transaction
from app.modules.transfers.models import Transfer


def _get_user_id(email: str = "user@example.com") -> uuid.UUID:
    db = SessionLocal()
    try:
        return db.scalar(select(User).where(User.email == email)).id
    finally:
        db.close()


def _seed_account(user_id: uuid.UUID, name: str, account_type: AccountType = AccountType.bank) -> uuid.UUID:
    db = SessionLocal()
    try:
        account = Account(
            user_id=user_id,
            name=name,
            account_type=account_type,
            opening_balance=Decimal("10000"),
            current_balance=Decimal("10000"),
        )
        db.add(account)
        db.commit()
        db.refresh(account)
        return account.id
    finally:
        db.close()


def _seed_category(user_id: uuid.UUID, kind: CategoryKind) -> uuid.UUID:
    db = SessionLocal()
    try:
        category = Category(user_id=user_id, name="Food" if kind == CategoryKind.expense else "Other", kind=kind)
        db.add(category)
        db.commit()
        db.refresh(category)
        return category.id
    finally:
        db.close()


def _ingest(client, auth_headers, raw_text: str, detected_at: datetime, sender: str = "NIC Asia Bank") -> dict:
    resp = client.post(
        "/detected-signals",
        headers=auth_headers,
        json={
            "source": "sms",
            "sender_identifier": sender,
            "raw_text": raw_text,
            "detected_at": detected_at.isoformat(),
        },
    )
    assert resp.status_code == 201
    return resp.json()


def test_unmatched_signal_is_parsed_and_listed_as_pending(client, auth_headers):
    now = datetime.now(timezone.utc)
    signal = _ingest(client, auth_headers, "Rs. 500.00 debited from your a/c XX1234 to eSewa.", now)

    assert signal["parsed_amount"] == "500.00"
    assert signal["parsed_direction"] == "debit"
    assert signal["parsed_account_hint"] == "1234"
    assert signal["status"] == "unmatched"

    pending = client.get("/detected-signals", headers=auth_headers).json()
    assert len(pending) == 1
    assert pending[0]["id"] == signal["id"]


def test_matching_debit_and_credit_within_window_become_paired_transfer_suggestion(client, auth_headers):
    now = datetime.now(timezone.utc)
    debit = _ingest(client, auth_headers, "Rs. 500 debited from your a/c to eSewa.", now, sender="NIC Asia Bank")
    credit = _ingest(
        client, auth_headers, "Rs. 500 credited to your eSewa wallet.", now + timedelta(minutes=2), sender="eSewa"
    )

    db = SessionLocal()
    try:
        debit_row = db.get(DetectedSignal, uuid.UUID(debit["id"]))
        credit_row = db.get(DetectedSignal, uuid.UUID(credit["id"]))
        assert debit_row.status == SignalStatus.matched
        assert credit_row.status == SignalStatus.matched
        assert debit_row.paired_signal_id == credit_row.id
        assert credit_row.paired_signal_id == debit_row.id
    finally:
        db.close()


def test_signals_outside_correlation_window_do_not_pair(client, auth_headers):
    now = datetime.now(timezone.utc)
    debit = _ingest(client, auth_headers, "Rs. 500 debited from your a/c to eSewa.", now)
    credit = _ingest(
        client, auth_headers, "Rs. 500 credited to your eSewa wallet.", now + timedelta(minutes=30), sender="eSewa"
    )

    db = SessionLocal()
    try:
        debit_row = db.get(DetectedSignal, uuid.UUID(debit["id"]))
        credit_row = db.get(DetectedSignal, uuid.UUID(credit["id"]))
        assert debit_row.status == SignalStatus.unmatched
        assert credit_row.status == SignalStatus.unmatched
        assert debit_row.paired_signal_id is None
    finally:
        db.close()


def test_credit_pairs_with_the_amount_matching_debit_not_just_the_closest_in_time(client, auth_headers):
    now = datetime.now(timezone.utc)
    # Two unrelated debits land at the same instant; only the 500 one is
    # actually the other half of the transfer the 500 credit belongs to.
    unrelated_debit = _ingest(client, auth_headers, "Rs. 250 debited for Daraz purchase.", now, sender="com.f1soft.esewa")
    transfer_debit = _ingest(client, auth_headers, "Rs. 500 debited from your a/c to eSewa.", now, sender="NIC Asia Bank")
    credit = _ingest(
        client, auth_headers, "Rs. 500 credited to your eSewa wallet.", now + timedelta(minutes=1), sender="eSewa"
    )

    db = SessionLocal()
    try:
        unrelated_row = db.get(DetectedSignal, uuid.UUID(unrelated_debit["id"]))
        transfer_debit_row = db.get(DetectedSignal, uuid.UUID(transfer_debit["id"]))
        credit_row = db.get(DetectedSignal, uuid.UUID(credit["id"]))

        assert unrelated_row.status == SignalStatus.unmatched
        assert unrelated_row.paired_signal_id is None

        assert transfer_debit_row.status == SignalStatus.matched
        assert credit_row.status == SignalStatus.matched
        assert transfer_debit_row.paired_signal_id == credit_row.id
        assert credit_row.paired_signal_id == transfer_debit_row.id
    finally:
        db.close()


def test_confirm_unmatched_signal_creates_a_transaction(client, auth_headers):
    user_id = _get_user_id()
    account_id = _seed_account(user_id, "eSewa", AccountType.esewa)
    category_id = _seed_category(user_id, CategoryKind.expense)

    signal = _ingest(client, auth_headers, "Rs. 150 debited for Daraz purchase.", datetime.now(timezone.utc))

    resp = client.post(
        f"/detected-signals/{signal['id']}/confirm-transaction",
        headers=auth_headers,
        json={"account_id": str(account_id), "category_id": str(category_id)},
    )
    assert resp.status_code == 200
    assert resp.json()["amount"] == "150.00"
    assert resp.json()["type"] == "expense"

    db = SessionLocal()
    try:
        transactions = list(db.scalars(select(Transaction).where(Transaction.user_id == user_id)))
        assert len(transactions) == 1
        assert transactions[0].source.value == "detected"

        signal_row = db.get(DetectedSignal, uuid.UUID(signal["id"]))
        assert signal_row.status == SignalStatus.confirmed
    finally:
        db.close()

    assert client.get("/detected-signals", headers=auth_headers).json() == []


def test_confirm_matched_pair_creates_one_transfer_not_two_transactions(client, auth_headers):
    user_id = _get_user_id()
    bank_account_id = _seed_account(user_id, "NIC Asia", AccountType.bank)
    esewa_account_id = _seed_account(user_id, "eSewa", AccountType.esewa)

    now = datetime.now(timezone.utc)
    debit = _ingest(client, auth_headers, "Rs. 500 debited from your a/c to eSewa.", now, sender="NIC Asia Bank")
    credit = _ingest(
        client, auth_headers, "Rs. 500 credited to your eSewa wallet.", now + timedelta(minutes=1), sender="eSewa"
    )

    resp = client.post(
        f"/detected-signals/{debit['id']}/confirm-transfer",
        headers=auth_headers,
        json={"from_account_id": str(bank_account_id), "to_account_id": str(esewa_account_id)},
    )
    assert resp.status_code == 200
    assert resp.json()["amount"] == "500.00"

    db = SessionLocal()
    try:
        assert len(list(db.scalars(select(Transaction).where(Transaction.user_id == user_id)))) == 0
        assert len(list(db.scalars(select(Transfer).where(Transfer.user_id == user_id)))) == 1

        debit_row = db.get(DetectedSignal, uuid.UUID(debit["id"]))
        credit_row = db.get(DetectedSignal, uuid.UUID(credit["id"]))
        assert debit_row.status == SignalStatus.confirmed
        assert credit_row.status == SignalStatus.confirmed
    finally:
        db.close()


def test_dismiss_unmatched_signal_creates_nothing(client, auth_headers):
    signal = _ingest(client, auth_headers, "Rs. 150 debited for Daraz purchase.", datetime.now(timezone.utc))

    resp = client.post(f"/detected-signals/{signal['id']}/dismiss", headers=auth_headers)
    assert resp.status_code == 204

    db = SessionLocal()
    try:
        assert db.get(DetectedSignal, uuid.UUID(signal["id"])).status == SignalStatus.dismissed
    finally:
        db.close()
    assert client.get("/detected-signals", headers=auth_headers).json() == []


def test_dismissing_one_side_of_a_pair_unpairs_the_other_instead_of_dismissing_it(client, auth_headers):
    now = datetime.now(timezone.utc)
    debit = _ingest(client, auth_headers, "Rs. 500 debited from your a/c to eSewa.", now)
    credit = _ingest(
        client, auth_headers, "Rs. 500 credited to your eSewa wallet.", now + timedelta(minutes=1), sender="eSewa"
    )

    resp = client.post(f"/detected-signals/{debit['id']}/dismiss", headers=auth_headers)
    assert resp.status_code == 204

    db = SessionLocal()
    try:
        debit_row = db.get(DetectedSignal, uuid.UUID(debit["id"]))
        credit_row = db.get(DetectedSignal, uuid.UUID(credit["id"]))
        assert debit_row.status == SignalStatus.dismissed
        assert credit_row.status == SignalStatus.unmatched
        assert credit_row.paired_signal_id is None
    finally:
        db.close()


def test_unparseable_signal_cannot_be_confirmed(client, auth_headers):
    user_id = _get_user_id()
    account_id = _seed_account(user_id, "Cash")
    category_id = _seed_category(user_id, CategoryKind.expense)

    signal = _ingest(client, auth_headers, "Your OTP is 834921, do not share it.", datetime.now(timezone.utc))
    assert signal["parsed_amount"] is None

    resp = client.post(
        f"/detected-signals/{signal['id']}/confirm-transaction",
        headers=auth_headers,
        json={"account_id": str(account_id), "category_id": str(category_id)},
    )
    assert resp.status_code == 400
