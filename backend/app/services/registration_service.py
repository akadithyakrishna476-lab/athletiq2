from typing import Any

from fastapi import HTTPException, status
from firebase_admin import firestore

from app.schemas.registration import (
    RegisterProfileData,
    RegisterProfileRequest,
)
from app.services.auth_service import AuthenticatedUser

USERS_COLLECTION = "users"
ATHLETES_COLLECTION = "athletes"


def register_athlete_profile(
    user: AuthenticatedUser,
    payload: RegisterProfileRequest,
    db: Any,
) -> tuple[RegisterProfileData, bool]:
    """Creates the athlete's Firestore profile under `users/{uid}`.

    Returns a tuple of `(profile_data, created)` where `created` is True when a
    new document was created and False when an identical profile already existed.
    Also creates/merges the compatible `athletes/{uid}` record used by existing
    onboarding and dashboard modules.
    """
    submitted_email = str(payload.email).strip().lower()
    if user.email is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Authenticated Firebase account does not have an email address.",
        )

    if user.email.strip().lower() != submitted_email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email must match the authenticated Firebase user.",
        )

    canonical_email = user.email.strip()
    dob_iso = payload.date_of_birth.isoformat()

    user_ref = db.collection(USERS_COLLECTION).document(user.uid)
    existing_snapshot = user_ref.get()

    if existing_snapshot.exists:
        existing_data = existing_snapshot.to_dict() or {}
        existing_email = str(existing_data.get("email") or "").strip().lower()
        if existing_email and existing_email != submitted_email:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Conflicting athlete profile already exists for this account.",
            )

        profile = RegisterProfileData(
            uid=user.uid,
            full_name=str(existing_data.get("full_name") or payload.full_name),
            email=str(existing_data.get("email") or canonical_email),
            date_of_birth=str(existing_data.get("date_of_birth") or dob_iso),
            gender=existing_data.get("gender"),
        )
        return profile, False

    user_doc = {
        "uid": user.uid,
        "full_name": payload.full_name,
        "email": canonical_email,
        "date_of_birth": dob_iso,
        "gender": payload.gender,
        "created_at": firestore.SERVER_TIMESTAMP,
        "updated_at": firestore.SERVER_TIMESTAMP,
        "profile_status": "incomplete",
    }

    user_ref.set(user_doc)

    # Keep existing `athletes/{uid}` collection synchronized for compatibility
    # with LoginScreen, OnboardingFlowScreen, and DashboardScreen.
    athlete_ref = db.collection(ATHLETES_COLLECTION).document(user.uid)
    athlete_snapshot = athlete_ref.get()
    if not athlete_snapshot.exists:
        athlete_ref.set(
            {
                "uid": user.uid,
                "fullName": payload.full_name,
                "email": canonical_email,
                "dateOfBirth": dob_iso,
                "gender": payload.gender,
                "onboardingStatus": "not_started",
                "createdAt": firestore.SERVER_TIMESTAMP,
                "updatedAt": firestore.SERVER_TIMESTAMP,
            },
            merge=True,
        )

    profile = RegisterProfileData(
        uid=user.uid,
        full_name=payload.full_name,
        email=canonical_email,
        date_of_birth=dob_iso,
        gender=payload.gender,
    )
    return profile, True
