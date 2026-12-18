from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import JSONResponse

from app.schemas.registration import (
    ErrorResponse,
    RegisterProfileRequest,
    RegisterProfileResponse,
)
from app.services.auth_service import (
    AuthenticatedUser,
    get_current_firebase_user,
)
from app.services.firebase_service import (
    FirebaseConfigurationError,
    get_firestore_client,
)
from app.services.registration_service import register_athlete_profile

router = APIRouter(prefix="/api/auth", tags=["Authentication"])


def get_db():
    """Dependency returning the Cloud Firestore client."""
    try:
        return get_firestore_client()
    except FirebaseConfigurationError as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Database service is not configured.",
        ) from exc


@router.post(
    "/register-profile",
    response_model=RegisterProfileResponse,
    status_code=status.HTTP_201_CREATED,
    responses={
        200: {"model": RegisterProfileResponse},
        201: {"model": RegisterProfileResponse},
        400: {"model": ErrorResponse},
        401: {"model": ErrorResponse},
        409: {"model": ErrorResponse},
        500: {"model": ErrorResponse},
    },
    summary="Create athlete profile after Firebase registration",
)
def register_profile(
    payload: RegisterProfileRequest,
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    """Stores the authenticated athlete's basic registration profile in Firestore."""
    try:
        profile, created = register_athlete_profile(
            user=current_user,
            payload=payload,
            db=db,
        )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Unable to create athlete profile.",
        ) from exc

    status_code = (
        status.HTTP_201_CREATED if created else status.HTTP_200_OK
    )
    message = (
        "Athlete profile created successfully"
        if created
        else "Athlete profile already exists"
    )
    response_payload = RegisterProfileResponse(
        success=True,
        message=message,
        data=profile,
    )
    return JSONResponse(
        status_code=status_code,
        content=response_payload.model_dump(),
    )
