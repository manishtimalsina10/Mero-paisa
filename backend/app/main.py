from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from slowapi.errors import RateLimitExceeded

from app.core.config import settings
from app.core.rate_limit import limiter
from app.modules.accounts.router import router as accounts_router
from app.modules.attachments.router import router as attachments_router
from app.modules.auth.router import router as auth_router
from app.modules.budgets.router import router as budgets_router
from app.modules.categories.router import router as categories_router
from app.modules.detected_signals.router import router as detected_signals_router
from app.modules.loans.router import router as loans_router
from app.modules.messaging.router import router as messaging_router
from app.modules.notifications.router import router as notifications_router
from app.modules.payment_methods.router import router as payment_methods_router
from app.modules.reports.dashboard_router import router as dashboard_router
from app.modules.reports.router import router as reports_router
from app.modules.transactions.router import router as transactions_router
from app.modules.transfers.router import router as transfers_router
from app.modules.users.router import router as users_router
from app.modules.voice.router import router as voice_router


def create_app() -> FastAPI:
    app = FastAPI(title="Mero Paisa API", version="0.1.0")

    app.state.limiter = limiter

    @app.exception_handler(RateLimitExceeded)
    def rate_limit_handler(request: Request, exc: RateLimitExceeded) -> JSONResponse:
        # slowapi's own default handler returns {"error": ...}, which doesn't
        # match every other endpoint's {"detail": ...} error shape -- clients
        # that only read `detail` would otherwise show a generic fallback
        # message instead of "too many attempts".
        return JSONResponse(
            status_code=429,
            content={"detail": "Too many attempts. Please wait a minute and try again."},
        )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins_list,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    for router in (
        auth_router,
        users_router,
        accounts_router,
        categories_router,
        transactions_router,
        transfers_router,
        budgets_router,
        loans_router,
        payment_methods_router,
        attachments_router,
        reports_router,
        dashboard_router,
        notifications_router,
        voice_router,
        messaging_router,
        detected_signals_router,
    ):
        app.include_router(router)

    @app.get("/health", tags=["health"])
    def health() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
