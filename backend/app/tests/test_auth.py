def test_register_login_and_me(client):
    resp = client.post(
        "/auth/register", json={"email": "a@example.com", "password": "password123", "full_name": "Alice"}
    )
    assert resp.status_code == 201
    assert resp.json()["email"] == "a@example.com"

    resp = client.post("/auth/login", json={"email": "a@example.com", "password": "password123"})
    assert resp.status_code == 200
    tokens = resp.json()
    assert tokens["access_token"] and tokens["refresh_token"]

    resp = client.get("/users/me", headers={"Authorization": f"Bearer {tokens['access_token']}"})
    assert resp.status_code == 200
    assert resp.json()["full_name"] == "Alice"


def test_login_wrong_password_rejected(client):
    client.post("/auth/register", json={"email": "b@example.com", "password": "password123", "full_name": "Bob"})
    resp = client.post("/auth/login", json={"email": "b@example.com", "password": "wrong-password"})
    assert resp.status_code == 401


def test_duplicate_registration_rejected(client):
    payload = {"email": "dup@example.com", "password": "password123", "full_name": "Dup"}
    assert client.post("/auth/register", json=payload).status_code == 201
    assert client.post("/auth/register", json=payload).status_code == 409


def test_protected_endpoint_requires_token(client):
    resp = client.get("/users/me")
    assert resp.status_code == 401


def test_refresh_token_rotates_and_old_token_is_rejected(client):
    client.post("/auth/register", json={"email": "r@example.com", "password": "password123", "full_name": "R"})
    tokens = client.post("/auth/login", json={"email": "r@example.com", "password": "password123"}).json()

    resp = client.post("/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert resp.status_code == 200
    new_tokens = resp.json()
    assert new_tokens["refresh_token"] != tokens["refresh_token"]

    # The old (rotated-out) refresh token must no longer work.
    resp = client.post("/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert resp.status_code == 401
