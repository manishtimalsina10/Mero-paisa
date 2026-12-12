from app.tests.test_accounts import create_account
from app.tests.test_transactions import get_balance


def test_lending_money_debits_account_and_is_not_an_expense(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="5000.00")

    resp = client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "lent",
            "counterparty_name": "Ramesh",
            "principal_amount": "1000.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    )
    assert resp.status_code == 201, resp.text
    loan = resp.json()
    assert loan["status"] == "active"
    assert loan["remaining_balance"] == "1000.00"
    assert get_balance(client, auth_headers, bank["id"]) == "4000.00"

    summary = client.get("/reports/summary?period=monthly&date=2026-01-15", headers=auth_headers).json()
    assert summary["total_expense"] in ("0.00", "0")


def test_borrowing_money_credits_account_and_is_not_income(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="1000.00")

    resp = client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "borrowed",
            "counterparty_name": "Sita",
            "principal_amount": "500.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    )
    assert resp.status_code == 201
    assert get_balance(client, auth_headers, bank["id"]) == "1500.00"

    summary = client.get("/reports/summary?period=monthly&date=2026-01-15", headers=auth_headers).json()
    assert summary["total_income"] in ("0.00", "0")


def test_partial_then_full_repayment_updates_status_and_balance_without_double_counting(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="5000.00")
    loan = client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "lent",
            "counterparty_name": "Ramesh",
            "principal_amount": "1000.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    ).json()
    assert get_balance(client, auth_headers, bank["id"]) == "4000.00"

    resp = client.post(
        f"/loans/{loan['id']}/repayments",
        headers=auth_headers,
        json={"amount": "400.00", "repayment_date": "2026-01-20", "account_id": bank["id"]},
    )
    assert resp.status_code == 201
    assert get_balance(client, auth_headers, bank["id"]) == "4400.00"

    loan = client.get(f"/loans/{loan['id']}", headers=auth_headers).json()
    assert loan["status"] == "partially_repaid"
    assert loan["remaining_balance"] == "600.00"

    resp = client.post(
        f"/loans/{loan['id']}/repayments",
        headers=auth_headers,
        json={"amount": "600.00", "repayment_date": "2026-01-25", "account_id": bank["id"]},
    )
    assert resp.status_code == 201
    assert get_balance(client, auth_headers, bank["id"]) == "5000.00"

    loan = client.get(f"/loans/{loan['id']}", headers=auth_headers).json()
    assert loan["status"] == "settled"
    assert loan["remaining_balance"] == "0.00"

    summary = client.get("/reports/summary?period=monthly&date=2026-01-15", headers=auth_headers).json()
    assert summary["total_income"] in ("0.00", "0")
    assert summary["total_expense"] in ("0.00", "0")


def test_repayment_exceeding_remaining_balance_is_rejected(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="5000.00")
    loan = client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "lent",
            "counterparty_name": "Ramesh",
            "principal_amount": "1000.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    ).json()

    resp = client.post(
        f"/loans/{loan['id']}/repayments",
        headers=auth_headers,
        json={"amount": "1500.00", "repayment_date": "2026-01-20", "account_id": bank["id"]},
    )
    assert resp.status_code == 400


def test_loans_summary_reports_outstanding_balances(client, auth_headers):
    bank = create_account(client, auth_headers, name="Bank", opening_balance="5000.00")
    client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "lent",
            "counterparty_name": "Ramesh",
            "principal_amount": "1000.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    )
    client.post(
        "/loans",
        headers=auth_headers,
        json={
            "direction": "borrowed",
            "counterparty_name": "Sita",
            "principal_amount": "300.00",
            "loan_date": "2026-01-15",
            "account_id": bank["id"],
        },
    )

    summary = client.get("/reports/loans-summary", headers=auth_headers).json()
    assert summary["total_lent_outstanding"] == "1000.00"
    assert summary["total_borrowed_outstanding"] == "300.00"
