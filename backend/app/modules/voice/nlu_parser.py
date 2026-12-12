"""Rule-based extraction of transaction fields from a speech transcript.

Deliberately NOT a machine-learned model for V1: the command vocabulary is
small and known (see the example phrases in the product spec), and a
keyword/regex approach is predictable, fast, free, and easy to extend as new
phrasings are reported by real users. The result is always a *suggestion*;
the mobile app shows it in an editable preview and the backend never saves a
transaction from this alone (see voice/router.py).

Keyword lists cover both Devanagari script and *romanized* Nepali (e.g.
"kharcha", "chiya khaja"), since on-device speech recognition and users
typing in Latin script both produce romanized text in practice, not just
Devanagari.
"""

import re
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal, InvalidOperation

EXPENSE_KEYWORDS = [
    "spent", "spend", "paid", "खर्च", "तिरेँ", "तिरें",
    "kharcha", "kharch", "khrcha", "tirey", "tire", "tireko",
    # "gave" (दिए/दियो) -- money handed to someone is a cash outflow, i.e. an
    # expense in transaction terms (voice entry doesn't create loan records).
    "diye", "diyo", "dinu bhayo",
]
INCOME_KEYWORDS = [
    "received", "earned", "salary", "income", "पाएँ", "पाएं", "आम्दानी", "तलब",
    "aamdani", "aaya", "talab", "paye", "payo",
    # "came" (आयो/आए) -- as in "paisa aayo" / "<person> bata aayo", money
    # arriving from someone.
    "aayo", "ayo",
]

TODAY_WORDS = ["today", "आज", "aaja"]
YESTERDAY_WORDS = ["yesterday", "हिजो", "hijo"]

CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "Food": [
        "lunch", "dinner", "breakfast", "food", "खाना", "खानामा",
        "khana", "khaja", "khajaa", "chiya", "nasta", "bhat", "khaana",
    ],
    "Transportation": [
        "taxi", "bus", "fuel", "petrol", "पेट्रोल", "भाडा",
        "bhada", "bhara", "tel",
    ],
    "Bills": ["electricity", "bill", "बिजुली", "बिल", "bijuli"],
    "Shopping": ["shopping", "clothes", "किनमेल", "kinmel"],
    "Health": [
        "medicine", "doctor", "hospital", "औषधि", "अस्पताल",
        "ausadhi", "aaushadi", "aspatal",
    ],
    "Salary": ["salary", "तलब", "talab"],
}

# Matches "500", "500.50", "रु. 500", "NPR 500", "1,500" -- after Devanagari
# digits (०-९) have been normalized to ASCII by _normalize_digits below.
_AMOUNT_RE = re.compile(r"(?:rs\.?|npr|रु\.?)?\s*([0-9][0-9,]*(?:\.[0-9]+)?)", re.IGNORECASE)

_DEVANAGARI_DIGITS = "०१२३४५६७८९"


def _normalize_digits(text: str) -> str:
    """Speech-to-text providers transcribing Nepali audio often emit
    Devanagari numerals (e.g. ५०० for 500) instead of ASCII digits."""
    return text.translate({ord(d): str(i) for i, d in enumerate(_DEVANAGARI_DIGITS)})

# Nepali informal multipliers sometimes used instead of writing the full number,
# e.g. "पन्ध्र सय" (fifteen hundred) = 1500. Only "सय" (hundred) and "हजार"
# (thousand) are handled; anything else falls through to a plain digit match.
_HUNDRED_WORDS = ["सय", "saya", "say"]
_THOUSAND_WORDS = ["हजार", "hajar"]


@dataclass
class ParsedTransaction:
    type: str | None  # "income" | "expense" | None if undetermined
    amount: Decimal | None
    category_suggestion: str | None
    transaction_date: date | None
    confidence: float
    raw_text: str


def _extract_amount(text: str) -> Decimal | None:
    text = _normalize_digits(text)
    match = _AMOUNT_RE.search(text)
    if not match:
        return None
    raw = match.group(1).replace(",", "")
    try:
        amount = Decimal(raw)
    except InvalidOperation:
        return None

    if any(word in text for word in _THOUSAND_WORDS):
        amount *= 1000
    elif any(word in text for word in _HUNDRED_WORDS):
        amount *= 100

    return amount if amount > 0 else None


def _extract_type(text_lower: str) -> str | None:
    if any(word in text_lower for word in EXPENSE_KEYWORDS):
        return "expense"
    if any(word in text_lower for word in INCOME_KEYWORDS):
        return "income"
    return None


def _extract_category(text_lower: str) -> str | None:
    for category, keywords in CATEGORY_KEYWORDS.items():
        if any(keyword in text_lower for keyword in keywords):
            return category
    return None


def _extract_date(text_lower: str, today: date) -> date | None:
    if any(word in text_lower for word in YESTERDAY_WORDS):
        return today - timedelta(days=1)
    if any(word in text_lower for word in TODAY_WORDS):
        return today
    return None


def parse_transcript(text: str, today: date | None = None) -> ParsedTransaction:
    today = today or date.today()
    text_lower = text.lower()

    amount = _extract_amount(text)
    explicit_type = _extract_type(text_lower)
    category = _extract_category(text_lower)
    transaction_date = _extract_date(text_lower, today)

    # No explicit verb ("spent"/"kharcha"/"received"/...) but a spending
    # category was still recognized, e.g. "50 rupaya ko chiya khaja" names
    # what was bought without saying "I spent". Naming a purchased category
    # overwhelmingly means an expense in this app's domain -- income is
    # essentially never phrased as just a category name -- so default to
    # expense rather than leaving the type blank. This default does not
    # count toward confidence the way an explicit verb would.
    type_ = explicit_type or ("expense" if category else None)

    signals_found = sum(x is not None for x in [amount, explicit_type, category])
    confidence = 0.0 if not text.strip() else min(1.0, 0.3 * signals_found)

    return ParsedTransaction(
        type=type_,
        amount=amount,
        category_suggestion=category,
        transaction_date=transaction_date or today,
        confidence=confidence,
        raw_text=text,
    )
