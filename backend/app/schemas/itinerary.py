"""Itinerary contract — the canonical generated-itinerary shape.

Single source of truth for: the API response, the Gemini ``response_schema``
(via ``pydantic_to_schema``), and the MySQL row mapping. The Swift DTOs in
``ios/TripSuggest/Data/DTOs/`` mirror these field-for-field (see
specs/001-trip-itinerary-mvp/contracts/api.md).
"""
from __future__ import annotations

import datetime as dt
from enum import Enum

from pydantic import BaseModel, Field, model_validator

MAX_TRIP_DAYS = 14


class BudgetTier(str, Enum):
    economico = "economico"
    moderado = "moderado"
    conforto = "conforto"
    luxo = "luxo"


class PartyType(str, Enum):
    sozinho = "sozinho"
    casal = "casal"
    familia = "familia"
    amigos = "amigos"


class Pace(str, Enum):
    relaxado = "relaxado"
    equilibrado = "equilibrado"
    intenso = "intenso"


class Interest(str, Enum):
    gastronomia = "gastronomia"
    cultura = "cultura"
    natureza = "natureza"
    vida_noturna = "vida_noturna"
    compras = "compras"
    aventura = "aventura"
    praia = "praia"
    historia = "historia"


class Period(str, Enum):
    manha = "manha"
    tarde = "tarde"
    noite = "noite"


class CostTier(str, Enum):
    gratuito = "gratuito"
    barato = "barato"
    medio = "medio"
    caro = "caro"


class GenerationSource(str, Enum):
    on_device = "on_device"
    gemini = "gemini"


class TravelPreferences(BaseModel):
    budget: BudgetTier
    party: PartyType
    pace: Pace
    interests: list[Interest] = Field(min_length=1)


class GenerateItineraryRequest(BaseModel):
    destination: str = Field(min_length=1, max_length=120)
    start_date: dt.date
    end_date: dt.date
    preferences: TravelPreferences

    @model_validator(mode="after")
    def _check_dates(self) -> "GenerateItineraryRequest":
        if self.end_date < self.start_date:
            raise ValueError("end_date must not be before start_date")
        if self.trip_days > MAX_TRIP_DAYS:
            raise ValueError(f"trip length must be at most {MAX_TRIP_DAYS} days")
        return self

    @property
    def trip_days(self) -> int:
        return (self.end_date - self.start_date).days + 1


class ActivityPayload(BaseModel):
    position: int = Field(ge=0)
    period: Period
    title: str = Field(min_length=1, max_length=80)
    description: str = Field(min_length=1, max_length=280)
    location_hint: str = Field(min_length=1, max_length=120)
    cost_tier: CostTier


class ItineraryDayPayload(BaseModel):
    day_index: int = Field(ge=0)
    date_label: str = Field(min_length=1, max_length=40)
    theme: str = Field(min_length=1, max_length=80)
    activities: list[ActivityPayload] = Field(min_length=2, max_length=4)


class GeneratedItinerary(BaseModel):
    """What Gemini must return (response_schema target)."""

    days: list[ItineraryDayPayload] = Field(min_length=1)


class ItineraryResponse(GeneratedItinerary):
    generation_source: GenerationSource
