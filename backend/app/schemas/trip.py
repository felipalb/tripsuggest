"""Trip CRUD contract + the API error envelope."""
from __future__ import annotations

import datetime as dt

from pydantic import BaseModel, Field

from app.schemas.itinerary import (
    GenerateItineraryRequest,
    GenerationSource,
    ItineraryDayPayload,
)


class ErrorEnvelope(BaseModel):
    code: str
    message: str


class TripCreateRequest(GenerateItineraryRequest):
    generation_source: GenerationSource
    days: list[ItineraryDayPayload] = Field(min_length=1)


class TripSummary(BaseModel):
    id: str
    destination: str
    start_date: dt.date
    end_date: dt.date
    generation_source: GenerationSource
    day_count: int
    created_at: dt.datetime


class TripResponse(BaseModel):
    id: str
    destination: str
    start_date: dt.date
    end_date: dt.date
    preferences: "TravelPreferencesOut"
    generation_source: GenerationSource
    created_at: dt.datetime
    days: list[ItineraryDayPayload]


class TravelPreferencesOut(BaseModel):
    budget: str
    party: str
    pace: str
    interests: list[str]


class TripListResponse(BaseModel):
    trips: list[TripSummary]
