from app.tests.test_accounts import create_account
from app.tests.test_transactions import get_balance


def test_transfer_moves_money_between_accounts_atomically(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", account_type="bank", opening_balance="5000.00")
    cash = create_account(client, auth_headers, name="Cash", account_type="cash", opening_balance="1000.00")

    resp = client.post(
        "/transfers",
        headers=auth_headers,
        json={
            "from_account_id": bank["id"],
            "to_account_id": cash["id"],
            "amount": "2000.00",
            "transfer_date": "2026-01-15",
        },
    )
    assert resp.status_code == 201, resp.text

    assert get_balance(client, auth_headers, bank["id"]) == "3000.00"
    assert get_balance(client, auth_headers, cash["id"]) == "3000.00"


def test_transfer_to_same_account_is_rejected(client, auth_headers):
    bank = create_account(client, auth_headers, opening_balance="1000.00")
    resp = client.post(
        "/transfers",
        headers=auth_headers,
        json={
            "from_account_id": bank["id"],
            "to_account_id": bank["id"],
            "amount": "100.00",
            "transfer_date": "2026-01-15",
        },
    )
    assert resp.status_code == 422


def test_transfer_exceeding_source_balance_is_rejected_and_leaves_balances_unchanged(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="100.00")
    cash = create_account(client, auth_headers, name="Cash", opening_balance="50.00")

    resp = client.post(
        "/transfers",
        headers=auth_headers,
        json={
            "from_account_id": bank["id"],
            "to_account_id": cash["id"],
            "amount": "500.00",
            "transfer_date": "2026-01-15",
        },
    )
    assert resp.status_code == 400

    # Failed transfer must not have partially applied -- both sides untouched.
    assert get_balance(client, auth_headers, bank["id"]) == "100.00"
    assert get_balance(client, auth_headers, cash["id"]) == "50.00"


def test_transfer_is_excluded_from_income_expense_reports(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="5000.00")
    cash = create_account(client, auth_headers, name="Cash", opening_balance="1000.00")

    client.post(
        "/transfers",
        headers=auth_headers,
        json={
            "from_account_id": bank["id"],
            "to_account_id": cash["id"],
            "amount": "2000.00",
            "transfer_date": "2026-01-15",
        },
    )

    resp = client.get("/reports/summary?period=monthly&date=2026-01-15", headers=auth_headers)
    summary = resp.json()
    assert summary["total_income"] == "0.00" or summary["total_income"] == "0"
    assert summary["total_expense"] == "0.00" or summary["total_expense"] == "0"
