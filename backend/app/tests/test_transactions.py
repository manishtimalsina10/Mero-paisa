from app.tests.test_accounts import create_account


def create_category(client, headers, name="Food", kind="expense"):
    resp = client.post("/categories", headers=headers, json={"name": name, "kind": kind})
    assert resp.status_code == 201, resp.text
    return resp.json()


def get_balance(client, headers, account_id) -> str:
    return client.get(f"/accounts/{account_id}", headers=headers).json()["current_balance"]


def test_expense_transaction_decreases_account_balance(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="1000.00")
    category = create_category(client, auth_headers, kind="expense")

    resp = client.post(
        "/transactions",
        headers=auth_headers,
        json={
            "type": "expense",
            "amount": "250.00",
            "account_id": account["id"],
            "category_id": category["id"],
            "transaction_date": "2026-01-15",
        },
    )
    assert resp.status_code == 201, resp.text
    assert get_balance(client, auth_headers, account["id"]) == "750.00"


def test_income_transaction_increases_account_balance(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="1000.00")
    category = create_category(client, auth_headers, name="Salary", kind="income")

    client.post(
        "/transactions",
        headers=auth_headers,
        json={
            "type": "income",
            "amount": "5000.00",
            "account_id": account["id"],
            "category_id": category["id"],
            "transaction_date": "2026-01-15",
        },
    )
    assert get_balance(client, auth_headers, account["id"]) == "6000.00"


def test_updating_transaction_amount_rebalances_account(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="1000.00")
    category = create_category(client, auth_headers, kind="expense")

    txn = client.post(
        "/transactions",
        headers=auth_headers,
        json={
            "type": "expense",
            "amount": "100.00",
            "account_id": account["id"],
            "category_id": category["id"],
            "transaction_date": "2026-01-15",
        },
    ).json()
    assert get_balance(client, auth_headers, account["id"]) == "900.00"

    client.patch(f"/transactions/{txn['id']}", headers=auth_headers, json={"amount": "300.00"})
    assert get_balance(client, auth_headers, account["id"]) == "700.00"


def test_deleting_transaction_reverses_its_effect_on_balance(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="1000.00")
    category = create_category(client, auth_headers, kind="expense")

    txn = client.post(
        "/transactions",
        headers=auth_headers,
        json={
            "type": "expense",
            "amount": "400.00",
            "account_id": account["id"],
            "category_id": category["id"],
            "transaction_date": "2026-01-15",
        },
    ).json()
    assert get_balance(client, auth_headers, account["id"]) == "600.00"

    resp = client.delete(f"/transactions/{txn['id']}", headers=auth_headers)
    assert resp.status_code == 204
    assert get_balance(client, auth_headers, account["id"]) == "1000.00"


def test_zero_or_negative_amount_is_rejected(client, auth_headers):
    account = create_account(client, auth_headers)
    category = create_category(client, auth_headers, kind="expense")

    resp = client.post(
        "/transactions",
        headers=auth_headers,
        json={
            "type": "expense",
            "amount": "0.00",
            "account_id": account["id"],
            "category_id": category["id"],
            "transaction_date": "2026-01-15",
        },
    )
    assert resp.status_code == 422


def test_idempotency_key_prevents_duplicate_transaction(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="1000.00")
    category = create_category(client, auth_headers, kind="expense")
    body = {
        "type": "expense",
        "amount": "100.00",
        "account_id": account["id"],
        "category_id": category["id"],
        "transaction_date": "2026-01-15",
    }
    headers = {**auth_headers, "Idempotency-Key": "fixed-key-1"}

    first = client.post("/transactions", headers=headers, json=body)
    second = client.post("/transactions", headers=headers, json=body)

    assert first.status_code == second.status_code == 201
    assert first.json()["id"] == second.json()["id"]
    assert get_balance(client, auth_headers, account["id"]) == "900.00"
