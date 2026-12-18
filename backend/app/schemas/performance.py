from datetime import date, datetime
from typing import Optional

from pydantic import BaseModel, Field


class CompetitionRecordSchema(BaseModel):
    competition_name: str = Field(..., min_length=1, max_length=120)
    event_name: str = Field(..., min_length=1, max_length=80)
    competition_date: date
    achieved_result: float = Field(..., ge=0)
    unit: str = Field(..., min_length=1, max_length=24)
    rank: Optional[str] = Field(default=None, max_length=40)


class EventPerformanceCreateRequest(BaseModel):
    primary_event: str = Field(..., min_length=1, max_length=80)
    secondary_events: list[str] = Field(default_factory=list)
    personal_best: Optional[float] = Field(default=None, ge=0)
    latest_performance: Optional[float] = Field(default=None, ge=0)
    target_performance: Optional[float] = Field(default=None, ge=0)
    unit: str = Field(default="s", min_length=1, max_length=24)
    training_experience: Optional[str] = Field(default=None, max_length=80)
    competitions: list[CompetitionRecordSchema] = Field(default_factory=list)


class EventPerformanceUpdateRequest(BaseModel):
    primary_event: Optional[str] = Field(default=None, min_length=1, max_length=80)
    secondary_events: Optional[list[str]] = None
    personal_best: Optional[float] = Field(default=None, ge=0)
    latest_performance: Optional[float] = Field(default=None, ge=0)
    target_performance: Optional[float] = Field(default=None, ge=0)
    unit: Optional[str] = Field(default=None, min_length=1, max_length=24)
    training_experience: Optional[str] = Field(default=None, max_length=80)
    competitions: Optional[list[CompetitionRecordSchema]] = None


class EventPerformanceRecord(BaseModel):
    id: str
    uid: str
    primary_event: str
    secondary_events: list[str] = Field(default_factory=list)
    personal_best: Optional[float] = None
    latest_performance: Optional[float] = None
    target_performance: Optional[float] = None
    unit: str = "s"
    training_experience: Optional[str] = None
    competitions: list[dict] = Field(default_factory=list)
    updated_at: Optional[datetime] = None
