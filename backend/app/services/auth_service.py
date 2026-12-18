from dataclasses import dataclass
from typing import Optional

from fastapi import Header, HTTPException, status
from firebase_admin import auth

from app.services.firebase_service import (
    FirebaseConfigurationError,
    verify_id_token,
)


@dataclass(frozen=True)
class AuthenticatedUser:
    """Represents a Firebase-authenticated user derived from a verified ID token."""

    uid: str
    email: Optional[str] = None


def _extract_bearer_token(authorization: Optional[str]) -> str:
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Firebase authentication token.",
        )
    parts = authorization.strip().split(" ", 1)
    if len(parts) != 2 or parts[0].lower() != "bearer" or not parts[1].strip():
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Authorization header format. Expected Bearer token.",
        )
    return parts[1].strip()


def get_current_firebase_user(
    authorization: Optional[str] = Header(default=None),
) -> AuthenticatedUser:
    """FastAPI dependency that verifies the Firebase ID token from Authorization header."""
    token = _extract_bearer_token(authorization)

    try:
        decoded = verify_id_token(token)
    except FirebaseConfigurationError as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Authentication service is not configured.",
        ) from exc
    except (
        auth.InvalidIdTokenError,
        auth.ExpiredIdTokenError,
        auth.RevokedIdTokenError,
        auth.CertificateFetchError,
        ValueError,
    ) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Firebase authentication token.",
        ) from exc
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unable to verify Firebase authentication token.",
        ) from exc

    uid = (decoded.get("uid") or decoded.get("sub") or "").strip()
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Firebase authentication token.",
        )

    email_raw = decoded.get("email")
    email = email_raw.strip() if isinstance(email_raw, str) and email_raw.strip() else None
    return AuthenticatedUser(uid=uid, email=email)
