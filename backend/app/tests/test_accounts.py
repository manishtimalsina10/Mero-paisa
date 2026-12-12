from app.tests.conftest import register_and_login


def create_account(client, headers, name="Cash", account_type="cash", opening_balance="1000.00"):
    resp = client.post(
        "/accounts",
        headers=headers,
        json={"name": name, "account_type": account_type, "opening_balance": opening_balance},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def test_create_account_sets_current_balance_to_opening_balance(client, auth_headers):
    account = create_account(client, auth_headers)
    assert account["current_balance"] == "1000.00"
    assert account["opening_balance"] == "1000.00"


def test_archive_account_hides_it_from_default_listing(client, auth_headers):
    account = create_account(client, auth_headers)
    client.post(f"/accounts/{account['id']}/archive", headers=auth_headers)

    resp = client.get("/accounts", headers=auth_headers)
    assert account["id"] not in [a["id"] for a in resp.json()]

    resp = client.get("/accounts?include_archived=true", headers=auth_headers)
    assert account["id"] in [a["id"] for a in resp.json()]


def test_users_cannot_see_each_others_accounts(client, auth_headers):
    account = create_account(client, auth_headers)
    other_headers = register_and_login(client, email="other@example.com")

    resp = client.get(f"/accounts/{account['id']}", headers=other_headers)
    assert resp.status_code == 404

    resp = client.get("/accounts", headers=other_headers)
    assert resp.json() == []
