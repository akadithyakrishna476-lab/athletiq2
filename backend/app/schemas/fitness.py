from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field

FitnessCategory = Literal[
    "Strength",
    "Speed",
    "Endurance",
    "Flexibility",
    "Coordination & Agility",
]


class FitnessAssessmentCreateRequest(BaseModel):
    category: FitnessCategory
    test_name: str = Field(..., min_length=1, max_length=120)
    result_value: float = Field(..., ge=0)
    unit: str = Field(..., min_length=1, max_length=32)
    notes: Optional[str] = Field(default=None, max_length=500)


class FitnessAssessmentUpdateRequest(BaseModel):
    result_value: Optional[float] = Field(default=None, ge=0)
    unit: Optional[str] = Field(default=None, min_length=1, max_length=32)
    notes: Optional[str] = Field(default=None, max_length=500)


class FitnessAssessmentRecord(BaseModel):
    id: str
    uid: str
    category: str
    test_name: str
    result_value: float
    unit: str
    notes: Optional[str] = None
    assessed_at: Optional[datetime] = None
