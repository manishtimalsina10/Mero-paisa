from app.tests.test_accounts import create_account
from app.tests.test_transactions import create_category


def spend(client, headers, account_id, category_id, amount, txn_date="2026-01-15"):
    resp = client.post(
        "/transactions",
        headers=headers,
        json={
            "type": "expense",
            "amount": amount,
            "account_id": account_id,
            "category_id": category_id,
            "transaction_date": txn_date,
        },
    )
    assert resp.status_code == 201, resp.text


def test_budget_summary_tracks_spent_and_remaining(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="10000.00")
    category = create_category(client, auth_headers, kind="expense")

    client.post(
        "/budgets",
        headers=auth_headers,
        json={"scope": "overall", "period_month": 1, "period_year": 2026, "amount_limit": "1000.00"},
    )
    spend(client, auth_headers, account["id"], category["id"], "300.00")

    summary = client.get("/budgets/summary?year=2026&month=1", headers=auth_headers).json()
    assert len(summary) == 1
    assert summary[0]["spent"] == "300.00"
    assert summary[0]["remaining"] == "700.00"
    assert summary[0]["utilization_pct"] == "30.00"


def test_crossing_80_percent_raises_a_notification(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="10000.00")
    category = create_category(client, auth_headers, kind="expense")

    client.post(
        "/budgets",
        headers=auth_headers,
        json={"scope": "overall", "period_month": 1, "period_year": 2026, "amount_limit": "1000.00"},
    )
    spend(client, auth_headers, account["id"], category["id"], "850.00")

    notifications = client.get("/notifications", headers=auth_headers).json()
    assert any(n["type"] == "budget_80" for n in notifications)
    assert not any(n["type"] == "budget_100" for n in notifications)


def test_crossing_100_percent_raises_a_notification_and_does_not_duplicate_80(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="10000.00")
    category = create_category(client, auth_headers, kind="expense")

    client.post(
        "/budgets",
        headers=auth_headers,
        json={"scope": "overall", "period_month": 1, "period_year": 2026, "amount_limit": "1000.00"},
    )
    spend(client, auth_headers, account["id"], category["id"], "850.00")
    spend(client, auth_headers, account["id"], category["id"], "200.00")

    notifications = client.get("/notifications", headers=auth_headers).json()
    budget_80_count = sum(1 for n in notifications if n["type"] == "budget_80")
    budget_100_count = sum(1 for n in notifications if n["type"] == "budget_100")
    assert budget_80_count == 1
    assert budget_100_count == 1


def test_category_scoped_budget_only_counts_that_category(client, auth_headers):
    account = create_account(client, auth_headers, opening_balance="10000.00")
    food = create_category(client, auth_headers, name="Food", kind="expense")
    travel = create_category(client, auth_headers, name="Travel", kind="expense")

    client.post(
        "/budgets",
        headers=auth_headers,
        json={
            "scope": "category",
            "category_id": food["id"],
            "period_month": 1,
            "period_year": 2026,
            "amount_limit": "500.00",
        },
    )
    spend(client, auth_headers, account["id"], food["id"], "200.00")
    spend(client, auth_headers, account["id"], travel["id"], "1000.00")

    summary = client.get("/budgets/summary?year=2026&month=1", headers=auth_headers).json()
    assert len(summary) == 1
    assert summary[0]["spent"] == "200.00"
