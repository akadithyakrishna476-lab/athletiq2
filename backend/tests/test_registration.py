import sys
from datetime import date, timedelta
from pathlib import Path
from typing import Any

import pytest
from fastapi.testclient import TestClient
from firebase_admin import auth as firebase_auth

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.main import create_app  # noqa: E402
from app.routers.auth import get_db  # noqa: E402


class _FakeSnapshot:
    def __init__(self, doc_id: str, data: dict[str, Any] | None):
        self.id = doc_id
        self._data = dict(data) if data is not None else None

    @property
    def exists(self) -> bool:
        return self._data is not None

    def to_dict(self) -> dict[str, Any] | None:
        return dict(self._data) if self._data is not None else None


class _FakeDocumentRef:
    def __init__(self, store: dict[str, dict[str, Any]], doc_id: str):
        self._store = store
        self._doc_id = doc_id

    def get(self) -> _FakeSnapshot:
        return _FakeSnapshot(self._doc_id, self._store.get(self._doc_id))

    def set(self, data: dict[str, Any], merge: bool = False) -> None:
        if merge and self._doc_id in self._store:
            merged = dict(self._store[self._doc_id])
            merged.update(data)
            self._store[self._doc_id] = merged
        else:
            self._store[self._doc_id] = dict(data)


class _FakeCollectionRef:
    def __init__(self, store: dict[str, dict[str, Any]]):
        self._store = store

    def document(self, doc_id: str) -> _FakeDocumentRef:
        return _FakeDocumentRef(self._store, doc_id)


class _FakeFirestoreDB:
    def __init__(self):
        self.collections: dict[str, dict[str, dict[str, Any]]] = {}

    def collection(self, name: str) -> _FakeCollectionRef:
        return _FakeCollectionRef(self.collections.setdefault(name, {}))


@pytest.fixture()
def fake_db() -> _FakeFirestoreDB:
    return _FakeFirestoreDB()


@pytest.fixture()
def client(fake_db: _FakeFirestoreDB, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    tokens = {
        "valid-token-jordan": {
            "uid": "firebase_uid_jordan",
            "email": "jordan@example.com",
        },
        "valid-token-alex": {
            "uid": "firebase_uid_alex",
            "email": "alex@example.com",
        },
    }

    def _fake_verify_id_token(id_token: str) -> dict[str, Any]:
        if id_token not in tokens:
            raise firebase_auth.InvalidIdTokenError("Invalid token")
        return tokens[id_token]

    monkeypatch.setattr(
        "app.services.auth_service.verify_id_token",
        _fake_verify_id_token,
    )

    app = create_app()
    app.dependency_overrides[get_db] = lambda: fake_db
    return TestClient(app)


def test_health_and_root(client: TestClient):
    root_res = client.get("/")
    assert root_res.status_code == 200
    assert root_res.json()["status"] == "Running successfully"

    health_res = client.get("/health")
    assert health_res.status_code == 200
    assert health_res.json() == {"status": "healthy"}


def test_register_profile_success_with_gender(
    client: TestClient, fake_db: _FakeFirestoreDB
):
    response = client.post(
        "/api/auth/register-profile",
        headers={"Authorization": "Bearer valid-token-jordan"},
        json={
            "full_name": "  Jordan   Taylor ",
            "email": "jordan@example.com",
            "date_of_birth": "2005-08-15",
            "gender": "Male",
        },
    )

    assert response.status_code == 201
    body = response.json()
    assert body == {
        "success": True,
        "message": "Athlete profile created successfully",
        "data": {
            "uid": "firebase_uid_jordan",
            "full_name": "Jordan Taylor",
            "email": "jordan@example.com",
            "date_of_birth": "2005-08-15",
            "gender": "Male",
        },
    }

    stored_user = fake_db.collections["users"]["firebase_uid_jordan"]
    assert stored_user["uid"] == "firebase_uid_jordan"
    assert stored_user["full_name"] == "Jordan Taylor"
    assert stored_user["email"] == "jordan@example.com"
    assert stored_user["date_of_birth"] == "2005-08-15"
    assert stored_user["gender"] == "Male"
    assert stored_user["profile_status"] == "incomplete"
    assert "created_at" in stored_user
    assert "updated_at" in stored_user

    stored_athlete = fake_db.collections["athletes"]["firebase_uid_jordan"]
    assert stored_athlete["uid"] == "firebase_uid_jordan"
    assert stored_athlete["fullName"] == "Jordan Taylor"
    assert stored_athlete["onboardingStatus"] == "not_started"


def test_register_profile_success_with_null_gender(
    client: TestClient, fake_db: _FakeFirestoreDB
):
    response = client.post(
        "/api/auth/register-profile",
        headers={"Authorization": "Bearer valid-token-alex"},
        json={
            "full_name": "Alex Rivera",
            "email": "alex@example.com",
            "date_of_birth": "2001-03-10",
            "gender": None,
        },
    )

    assert response.status_code == 201
    body = response.json()
    assert body["data"]["gender"] is None
    assert fake_db.collections["users"]["firebase_uid_alex"]["gender"] is None


def test_register_profile_ignores_body_uid_and_uses_token_uid(
    client: TestClient, fake_db: _FakeFirestoreDB
):
    response = client.post(
        "/api/auth/register-profile",
        headers={"Authorization": "Bearer valid-token-jordan"},
        json={
            "uid": "spoofed_other_user_uid",
            "full_name": "Jordan Taylor",
            "email": "jordan@example.com",
            "date_of_birth": "2005-08-15",
            "gender": "Prefer not to say",
        },
    )

    assert response.status_code == 201
    assert response.json()["data"]["uid"] == "firebase_uid_jordan"
    assert "spoofed_other_user_uid" not in fake_db.collections.get("users", {})


def test_register_profile_missing_or_invalid_token_returns_401(client: TestClient):
    payload = {
        "full_name": "Jordan Taylor",
        "email": "jordan@example.com",
        "date_of_birth": "2005-08-15",
        "gender": "Male",
    }

    missing_res = client.post("/api/auth/register-profile", json=payload)
    assert missing_res.status_code == 401
    assert missing_res.json()["success"] is False

    invalid_res = client.post(
        "/api/auth/register-profile",
        headers={"Authorization": "Bearer invalid-token"},
        json=payload,
    )
    assert invalid_res.status_code == 401
    assert invalid_res.json()["success"] is False


def test_register_profile_validation_errors_return_400(client: TestClient):
    headers = {"Authorization": "Bearer valid-token-jordan"}

    # Empty full name
    res_empty_name = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "   ",
            "email": "jordan@example.com",
            "date_of_birth": "2005-08-15",
        },
    )
    assert res_empty_name.status_code == 400
    assert res_empty_name.json()["success"] is False

    # Invalid email
    res_bad_email = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "Jordan Taylor",
            "email": "not-an-email",
            "date_of_birth": "2005-08-15",
        },
    )
    assert res_bad_email.status_code == 400
    assert res_bad_email.json()["success"] is False

    # Email mismatch with authenticated Firebase user
    res_mismatch_email = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "Jordan Taylor",
            "email": "someoneelse@example.com",
            "date_of_birth": "2005-08-15",
        },
    )
    assert res_mismatch_email.status_code == 400
    assert res_mismatch_email.json()["success"] is False

    # Invalid date format
    res_bad_dob = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "Jordan Taylor",
            "email": "jordan@example.com",
            "date_of_birth": "15/08/2005",
        },
    )
    assert res_bad_dob.status_code == 400
    assert res_bad_dob.json()["success"] is False

    # Future date of birth
    future_dob = (date.today() + timedelta(days=1)).isoformat()
    res_future_dob = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "Jordan Taylor",
            "email": "jordan@example.com",
            "date_of_birth": future_dob,
        },
    )
    assert res_future_dob.status_code == 400
    assert res_future_dob.json()["success"] is False

    # Invalid gender
    res_bad_gender = client.post(
        "/api/auth/register-profile",
        headers=headers,
        json={
            "full_name": "Jordan Taylor",
            "email": "jordan@example.com",
            "date_of_birth": "2005-08-15",
            "gender": "InvalidOption",
        },
    )
    assert res_bad_gender.status_code == 400
    assert res_bad_gender.json()["success"] is False


def test_register_profile_duplicate_idempotent_and_conflict(
    client: TestClient, fake_db: _FakeFirestoreDB
):
    headers = {"Authorization": "Bearer valid-token-jordan"}
    payload = {
        "full_name": "Jordan Taylor",
        "email": "jordan@example.com",
        "date_of_birth": "2005-08-15",
        "gender": "Male",
    }

    first = client.post("/api/auth/register-profile", headers=headers, json=payload)
    assert first.status_code == 201

    second = client.post("/api/auth/register-profile", headers=headers, json=payload)
    assert second.status_code == 200
    assert second.json()["success"] is True
    assert second.json()["message"] == "Athlete profile already exists"

    # Simulate conflicting stored email for the same UID
    fake_db.collections["users"]["firebase_uid_jordan"]["email"] = "other@example.com"
    conflict = client.post("/api/auth/register-profile", headers=headers, json=payload)
    assert conflict.status_code == 409
    assert conflict.json()["success"] is False
