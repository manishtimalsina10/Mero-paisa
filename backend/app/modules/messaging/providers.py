import hashlib
import hmac
from abc import ABC, abstractmethod
from dataclasses import dataclass

import httpx

from app.core.config import settings


@dataclass
class IncomingMessage:
    platform_user_id: str
    text: str


class MessagingProvider(ABC):
    @abstractmethod
    def extract_incoming(self, payload: dict) -> IncomingMessage | None:
        """None for webhook events that aren't a plain text message worth
        acting on (delivery/read receipts, non-text attachments, etc.)."""

    @abstractmethod
    def send_message(self, platform_user_id: str, text: str) -> None: ...


class ViberProvider(MessagingProvider):
    _API_URL = "https://chatapi.viber.com/pa/send_message"

    def extract_incoming(self, payload: dict) -> IncomingMessage | None:
        if payload.get("event") != "message":
            return None
        sender_id = payload.get("sender", {}).get("id")
        text = payload.get("message", {}).get("text")
        if not sender_id or not text:
            return None
        return IncomingMessage(platform_user_id=sender_id, text=text)

    def send_message(self, platform_user_id: str, text: str) -> None:
        httpx.post(
            self._API_URL,
            json={
                "receiver": platform_user_id,
                "min_api_version": 1,
                "sender": {"name": "Mero Paisa"},
                "type": "text",
                "text": text,
            },
            headers={"X-Viber-Auth-Token": settings.viber_bot_auth_token},
            timeout=10,
        )


class WhatsAppProvider(MessagingProvider):
    def extract_incoming(self, payload: dict) -> IncomingMessage | None:
        try:
            message = payload["entry"][0]["changes"][0]["value"]["messages"][0]
        except (KeyError, IndexError, TypeError):
            return None
        if message.get("type") != "text":
            return None
        return IncomingMessage(platform_user_id=message["from"], text=message["text"]["body"])

    def send_message(self, platform_user_id: str, text: str) -> None:
        url = f"https://graph.facebook.com/v21.0/{settings.whatsapp_phone_number_id}/messages"
        httpx.post(
            url,
            json={"messaging_product": "whatsapp", "to": platform_user_id, "type": "text", "text": {"body": text}},
            headers={"Authorization": f"Bearer {settings.whatsapp_access_token}"},
            timeout=10,
        )


def verify_whatsapp_signature(raw_body: bytes, signature_header: str | None) -> bool:
    if not signature_header or not settings.whatsapp_app_secret:
        return False
    expected = "sha256=" + hmac.new(settings.whatsapp_app_secret.encode(), raw_body, hashlib.sha256).hexdigest()
    return hmac.compare_digest(expected, signature_header)
