from fastapi import APIRouter, Header, Query, Request, Response
from fastapi.responses import PlainTextResponse

from app.core.config import settings
from app.core.dependencies import CurrentUser, DbSession
from app.modules.messaging.models import MessagingPlatform
from app.modules.messaging.providers import ViberProvider, WhatsAppProvider, verify_whatsapp_signature
from app.modules.messaging.schemas import LinkCodeResponse
from app.modules.messaging.service import generate_link_code, handle_incoming_message

router = APIRouter(tags=["messaging"])

_viber_provider = ViberProvider()
_whatsapp_provider = WhatsAppProvider()


@router.post("/messaging/link-code", response_model=LinkCodeResponse)
def create_link_code(current_user: CurrentUser, db: DbSession) -> LinkCodeResponse:
    code, expires_in_minutes = generate_link_code(db, current_user.id)
    return LinkCodeResponse(code=code, expires_in_minutes=expires_in_minutes)


@router.post("/webhooks/viber")
async def viber_webhook(request: Request, db: DbSession) -> Response:
    payload = await request.json()
    incoming = _viber_provider.extract_incoming(payload)
    if incoming is not None:
        reply = handle_incoming_message(db, MessagingPlatform.viber, incoming.platform_user_id, incoming.text)
        _viber_provider.send_message(incoming.platform_user_id, reply)
    return Response(status_code=200)


@router.get("/webhooks/whatsapp")
def whatsapp_verify(
    hub_mode: str | None = Query(default=None, alias="hub.mode"),
    hub_challenge: str | None = Query(default=None, alias="hub.challenge"),
    hub_verify_token: str | None = Query(default=None, alias="hub.verify_token"),
) -> Response:
    if hub_mode == "subscribe" and hub_challenge and hub_verify_token == settings.whatsapp_verify_token:
        return PlainTextResponse(hub_challenge)
    return Response(status_code=403)


@router.post("/webhooks/whatsapp")
async def whatsapp_webhook(
    request: Request,
    db: DbSession,
    x_hub_signature_256: str | None = Header(default=None),
) -> Response:
    raw_body = await request.body()
    if not verify_whatsapp_signature(raw_body, x_hub_signature_256):
        return Response(status_code=403)

    payload = await request.json()
    incoming = _whatsapp_provider.extract_incoming(payload)
    if incoming is not None:
        reply = handle_incoming_message(db, MessagingPlatform.whatsapp, incoming.platform_user_id, incoming.text)
        _whatsapp_provider.send_message(incoming.platform_user_id, reply)
    return Response(status_code=200)
