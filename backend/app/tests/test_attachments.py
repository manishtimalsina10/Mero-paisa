import io

from app.tests.test_accounts import create_account
from app.tests.test_transactions import create_category


def create_transaction(client, headers, account_id, category_id):
    resp = client.post(
        "/transactions",
        headers=headers,
        json={
            "type": "expense",
            "amount": "100.00",
            "account_id": account_id,
            "category_id": category_id,
            "transaction_date": "2026-01-15",
        },
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def test_upload_get_and_delete_attachment_for_a_transaction(client, auth_headers):
    account = create_account(client, auth_headers)
    category = create_category(client, auth_headers, kind="expense")
    txn = create_transaction(client, auth_headers, account["id"], category["id"])

    fake_image = io.BytesIO(b"\xff\xd8\xff\xe0fake-jpeg-bytes")
    resp = client.post(
        "/attachments",
        headers=auth_headers,
        data={"owner_type": "transaction", "owner_id": txn["id"]},
        files={"file": ("receipt.jpg", fake_image, "image/jpeg")},
    )
    assert resp.status_code == 201, resp.text
    attachment = resp.json()
    assert attachment["original_filename"] == "receipt.jpg"
    assert attachment["owner_id"] == txn["id"]

    resp = client.get(f"/attachments/{attachment['id']}", headers=auth_headers)
    assert resp.status_code == 200

    resp = client.delete(f"/attachments/{attachment['id']}", headers=auth_headers)
    assert resp.status_code == 204

    resp = client.get(f"/attachments/{attachment['id']}", headers=auth_headers)
    assert resp.status_code == 404


def test_list_attachments_by_owner_and_fetch_content(client, auth_headers):
    account = create_account(client, auth_headers)
    category = create_category(client, auth_headers, kind="expense")
    txn = create_transaction(client, auth_headers, account["id"], category["id"])

    raw_bytes = b"\xff\xd8\xff\xe0fake-jpeg-bytes"
    upload = client.post(
        "/attachments",
        headers=auth_headers,
        data={"owner_type": "transaction", "owner_id": txn["id"]},
        files={"file": ("receipt.jpg", io.BytesIO(raw_bytes), "image/jpeg")},
    ).json()

    resp = client.get(
        "/attachments",
        headers=auth_headers,
        params={"owner_type": "transaction", "owner_id": txn["id"]},
    )
    assert resp.status_code == 200
    listed = resp.json()
    assert len(listed) == 1
    assert listed[0]["id"] == upload["id"]

    resp = client.get(f"/attachments/{upload['id']}/content", headers=auth_headers)
    assert resp.status_code == 200
    assert resp.content == raw_bytes
    assert resp.headers["content-type"] == "image/jpeg"


def test_attachment_rejects_unsupported_file_type(client, auth_headers):
    account = create_account(client, auth_headers)
    category = create_category(client, auth_headers, kind="expense")
    txn = create_transaction(client, auth_headers, account["id"], category["id"])

    resp = client.post(
        "/attachments",
        headers=auth_headers,
        data={"owner_type": "transaction", "owner_id": txn["id"]},
        files={"file": ("receipt.pdf", io.BytesIO(b"%PDF-1.4"), "application/pdf")},
    )
    assert resp.status_code == 400


def test_cannot_attach_to_another_users_transaction(client, auth_headers):
    from app.tests.conftest import register_and_login

    account = create_account(client, auth_headers)
    category = create_category(client, auth_headers, kind="expense")
    txn = create_transaction(client, auth_headers, account["id"], category["id"])

    other_headers = register_and_login(client, email="attacker@example.com")
    resp = client.post(
        "/attachments",
        headers=other_headers,
        data={"owner_type": "transaction", "owner_id": txn["id"]},
        files={"file": ("receipt.jpg", io.BytesIO(b"\xff\xd8\xff\xe0"), "image/jpeg")},
    )
    assert resp.status_code == 404
