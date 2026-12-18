from datetime import date
from typing import Literal, Optional

from pydantic import BaseModel, EmailStr, Field, field_validator

AllowedGender = Literal["Male", "Female", "Other", "Prefer not to say"]
ALLOWED_GENDERS: tuple[str, ...] = (
    "Male",
    "Female",
    "Other",
    "Prefer not to say",
)


class RegisterProfileRequest(BaseModel):
    """Validated athlete registration payload sent after Firebase Auth succeeds."""

    full_name: str = Field(..., max_length=120)
    email: EmailStr
    date_of_birth: date
    gender: Optional[AllowedGender] = None

    @field_validator("full_name", mode="before")
    @classmethod
    def validate_full_name(cls, value: object) -> str:
        if not isinstance(value, str):
            raise ValueError("Full name must be a text value.")
        cleaned = " ".join(value.strip().split())
        if not cleaned:
            raise ValueError("Full name must not be empty.")
        return cleaned

    @field_validator("email", mode="before")
    @classmethod
    def normalize_email(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip()
        return value

    @field_validator("date_of_birth")
    @classmethod
    def validate_date_of_birth(cls, value: date) -> date:
        if value > date.today():
            raise ValueError("Date of birth cannot be in the future.")
        if value < date(1900, 1, 1):
            raise ValueError("Date of birth must be on or after 1900-01-01.")
        return value

    @field_validator("gender", mode="before")
    @classmethod
    def normalize_gender(cls, value: object) -> object:
        if value is None:
            return None
        if isinstance(value, str):
            trimmed = value.strip()
            if not trimmed:
                return None
            return trimmed
        return value


class RegisterProfileData(BaseModel):
    """Public athlete profile returned after registration."""

    uid: str
    full_name: str
    email: str
    date_of_birth: str
    gender: Optional[str] = None


class RegisterProfileResponse(BaseModel):
    """Standard success envelope for registration profile creation."""

    success: bool = True
    message: str
    data: RegisterProfileData


class ErrorResponse(BaseModel):
    """Standard error envelope for API failures."""

    success: bool = False
    message: str
