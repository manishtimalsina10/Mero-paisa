import os

os.environ.setdefault("DATABASE_URL", "postgresql+psycopg://meropaisa@localhost:5544/meropaisa_test")

import pytest
from fastapi.testclient import TestClient

from app.core.rate_limit import limiter
from app.db.base import Base
from app.db.session import engine
from app.main import app


@pytest.fixture(autouse=True)
def _reset_schema():
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    limiter.reset()
    yield


@pytest.fixture
def client():
    with TestClient(app) as c:
        yield c


def register_and_login(client: TestClient, email: str = "user@example.com") -> dict[str, str]:
    client.post("/auth/register", json={"email": email, "password": "password123", "full_name": "Test User"})
    resp = client.post("/auth/login", json={"email": email, "password": "password123"})
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def auth_headers(client: TestClient) -> dict[str, str]:
    return register_and_login(client)
