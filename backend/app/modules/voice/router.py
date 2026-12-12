from fastapi import APIRouter, File, UploadFile

from app.core.dependencies import CurrentUser
from app.modules.voice.nlu_parser import parse_transcript
from app.modules.voice.schemas import ParseTextRequest, ParseTextResponse, TranscribeResponse
from app.modules.voice.speech_provider import get_speech_provider

router = APIRouter(prefix="/voice", tags=["voice"])

# Below this confidence the mobile app must fall back to manual entry rather
# than presenting a shaky auto-filled preview.
MIN_CONFIDENCE_FOR_PREVIEW = 0.3


@router.post("/transcribe", response_model=TranscribeResponse)
async def transcribe(current_user: CurrentUser, file: UploadFile = File(...), language_hint: str | None = None):
    audio_bytes = await file.read()
    transcript = get_speech_provider().transcribe(audio_bytes, language_hint)
    return TranscribeResponse(
        transcript=transcript.text, detected_language=transcript.detected_language, confidence=transcript.confidence
    )


@router.post("/parse", response_model=ParseTextResponse)
def parse(data: ParseTextRequest, current_user: CurrentUser):
    parsed = parse_transcript(data.text)
    return ParseTextResponse(
        type=parsed.type,
        amount=parsed.amount,
        category_suggestion=parsed.category_suggestion,
        transaction_date=parsed.transaction_date,
        confidence=parsed.confidence,
        requires_manual_entry=parsed.confidence < MIN_CONFIDENCE_FOR_PREVIEW or parsed.amount is None,
        raw_text=parsed.raw_text,
    )
