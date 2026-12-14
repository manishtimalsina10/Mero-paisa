import re
from decimal import Decimal, InvalidOperation

from app.modules.detected_signals.models import SignalDirection

# Deliberately requires a currency marker (Rs./NPR/रु/Rupees) rather than
# matching any bare number -- a bank/wallet message is full of other
# digit strings (account numbers, reference IDs, dates) that would
# otherwise get mistaken for the amount. Missing the amount just means the
# signal sits in the review queue unparsed rather than silently wrong.
_AMOUNT_RE = re.compile(r"(?:rs\.?|npr|रु\.?|rupees?)\s*\.?\s*([\d,]+(?:\.\d{1,2})?)", re.IGNORECASE)

# Ordered so a more specific phrase ("transferred to"/"transferred from")
# is checked before a generic one that could appear in either direction.
_DEBIT_KEYWORDS = [
    "transferred to",
    "debited",
    "withdrawn",
    "deducted",
    "debit of",
    "sent to",
    "paid to",
]
_CREDIT_KEYWORDS = [
    "transferred from",
    "credited",
    "deposited",
    "credit of",
    "received from",
    "refund",
]

# "a/c **1234", "account ending 1234", "wallet xx5678" -- the last few
# digits of the sender's own account/wallet number, shown only as a hint
# for the user reviewing the suggestion, never used to auto-pick a Mero
# Paisa account (a bank SMS has no idea which of the user's own accounts
# in this app that number maps to).
_ACCOUNT_HINT_RE = re.compile(r"(?:a/?c|acct|account|wallet)[^\d]{0,12}(?:x+|\*+)?(\d{3,6})", re.IGNORECASE)


def extract_amount(text: str) -> Decimal | None:
    match = _AMOUNT_RE.search(text)
    if not match:
        return None
    raw = match.group(1).replace(",", "")
    try:
        amount = Decimal(raw)
    except InvalidOperation:
        return None
    return amount if amount > 0 else None


def extract_direction(text: str) -> SignalDirection | None:
    text_lower = text.lower()
    if any(word in text_lower for word in _DEBIT_KEYWORDS):
        return SignalDirection.debit
    if any(word in text_lower for word in _CREDIT_KEYWORDS):
        return SignalDirection.credit
    return None


def extract_account_hint(text: str) -> str | None:
    match = _ACCOUNT_HINT_RE.search(text)
    return match.group(1) if match else None


def parse_signal_text(text: str) -> tuple[Decimal | None, SignalDirection | None, str | None]:
    return extract_amount(text), extract_direction(text), extract_account_hint(text)
