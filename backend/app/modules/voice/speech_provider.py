"""Speech-to-text provider abstraction. V1 ships a "noop" stub so the rest of
the voice-entry pipeline (parse -> preview -> confirm -> save) is testable
without a live cloud credential. Swapping in a real provider (Google Cloud
Speech-to-Text, Whisper-based API, etc.) means implementing this interface
and flipping SPEECH_PROVIDER in config -- no other code changes.
"""

from abc import ABC, abstractmethod
from dataclasses import dataclass

from app.core.config import settings


@dataclass
class Transcript:
    text: str
    detected_language: str  # "en", "ne", or "mixed"
    confidence: float  # 0.0-1.0; low confidence should push the UI toward manual entry


class SpeechProvider(ABC):
    @abstractmethod
    def transcribe(self, audio_bytes: bytes, language_hint: str | None = None) -> Transcript: ...


class NoopSpeechProvider(SpeechProvider):
    """Returns an empty, zero-confidence transcript. Always triggers the
    manual-entry fallback -- used until a real provider is configured."""

    def transcribe(self, audio_bytes: bytes, language_hint: str | None = None) -> Transcript:
        return Transcript(text="", detected_language=language_hint or "en", confidence=0.0)


def get_speech_provider() -> SpeechProvider:
    if settings.speech_provider == "google":
        raise NotImplementedError(
            "Google Cloud Speech-to-Text integration is not wired up yet; "
            "set SPEECH_PROVIDER=noop until it is implemented."
        )
    return NoopSpeechProvider()
