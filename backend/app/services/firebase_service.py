import json
from pathlib import Path
from typing import Any

import firebase_admin
from firebase_admin import auth, credentials, firestore

from app.core.config import get_settings


class FirebaseConfigurationError(RuntimeError):
    """Raised when Firebase Admin SDK cannot be initialized."""


def get_firebase_app() -> firebase_admin.App:
    """Returns the singleton Firebase Admin app, initializing it on first use."""
    try:
        return firebase_admin.get_app()
    except ValueError:
        pass

    settings = get_settings()
    options = {"projectId": settings.firebase_project_id}

    try:
        if settings.firebase_credentials_json:
            cert_data = json.loads(settings.firebase_credentials_json)
            cred = credentials.Certificate(cert_data)
            return firebase_admin.initialize_app(cred, options=options)

        if settings.firebase_credentials_path:
            cred_path = Path(settings.firebase_credentials_path)
            if not cred_path.is_file():
                raise FirebaseConfigurationError(
                    "Configured Firebase credentials file was not found."
                )
            cred = credentials.Certificate(str(cred_path))
            return firebase_admin.initialize_app(cred, options=options)

        return firebase_admin.initialize_app(options=options)
    except FirebaseConfigurationError:
        raise
    except Exception as exc:
        raise FirebaseConfigurationError(
            "Unable to initialize Firebase Admin SDK."
        ) from exc


def verify_id_token(id_token: str) -> dict[str, Any]:
    """Verifies a Firebase ID token and returns its decoded claims."""
    app = get_firebase_app()
    return auth.verify_id_token(id_token, app=app)


def get_firestore_client():
    """Returns a Cloud Firestore client bound to the initialized Firebase app."""
    app = get_firebase_app()
    return firestore.client(app=app)
