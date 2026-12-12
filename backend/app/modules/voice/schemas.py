from datetime import date
from decimal import Decimal

from pydantic import BaseModel


class TranscribeResponse(BaseModel):
    transcript: str
    detected_language: str
    confidence: float


class ParseTextRequest(BaseModel):
    text: str
    language_hint: str | None = None


class ParseTextResponse(BaseModel):
    type: str | None
    amount: Decimal | None
    category_suggestion: str | None
    transaction_date: date | None
    confidence: float
    requires_manual_entry: bool
    raw_text: str
