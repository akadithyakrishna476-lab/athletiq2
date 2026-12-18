from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field

AllowedGender = Literal["Male", "Female", "Other", "Prefer not to say"]


class AnthropometricCreateRequest(BaseModel):
    # Section 01 - Athlete Information (3 fields)
    athlete_name: str = Field(..., min_length=1, max_length=120)
    age: int = Field(..., gt=0, lt=120)
    gender: AllowedGender

    # Section 02 - Basic Body Measurements (3 fields)
    height_cm: float = Field(..., gt=0, lt=300)
    weight_kg: float = Field(..., gt=0, lt=350)
    sitting_height_cm: float = Field(..., gt=0, lt=180)

    # Section 03 - Limb Measurements (3 fields)
    arm_span_cm: float = Field(..., gt=0, lt=320)
    arm_length_cm: float = Field(..., gt=0, lt=180)
    leg_length_cm: float = Field(..., gt=0, lt=180)

    # Section 04 - Body Circumference (7 fields, optional for draft saving)
    chest_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    waist_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    hip_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    thigh_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=150)
    calf_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    biceps_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    forearm_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    is_draft: bool = False


class AnthropometricUpdateRequest(BaseModel):
    athlete_name: Optional[str] = Field(default=None, min_length=1, max_length=120)
    age: Optional[int] = Field(default=None, gt=0, lt=120)
    gender: Optional[AllowedGender] = None
    height_cm: Optional[float] = Field(default=None, gt=0, lt=300)
    weight_kg: Optional[float] = Field(default=None, gt=0, lt=350)
    sitting_height_cm: Optional[float] = Field(default=None, gt=0, lt=180)
    arm_span_cm: Optional[float] = Field(default=None, gt=0, lt=320)
    arm_length_cm: Optional[float] = Field(default=None, gt=0, lt=180)
    leg_length_cm: Optional[float] = Field(default=None, gt=0, lt=180)
    chest_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    waist_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    hip_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=250)
    thigh_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=150)
    calf_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    biceps_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    forearm_circumference_cm: Optional[float] = Field(default=None, gt=0, lt=100)
    is_draft: Optional[bool] = None


def calculate_bmi(weight_kg: float, height_cm: float) -> float:
    height_m = height_cm / 100.0
    return round(weight_kg / (height_m * height_m), 2)


class AnthropometricRecord(BaseModel):
    id: str
    uid: str
    athlete_name: str
    age: int
    gender: str
    height_cm: float
    weight_kg: float
    bmi: float
    sitting_height_cm: float
    arm_span_cm: float
    arm_length_cm: float
    leg_length_cm: float
    chest_circumference_cm: Optional[float] = None
    waist_circumference_cm: Optional[float] = None
    hip_circumference_cm: Optional[float] = None
    thigh_circumference_cm: Optional[float] = None
    calf_circumference_cm: Optional[float] = None
    biceps_circumference_cm: Optional[float] = None
    forearm_circumference_cm: Optional[float] = None
    is_draft: bool = False
    updated_at: Optional[datetime] = None
