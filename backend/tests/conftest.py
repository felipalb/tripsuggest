"""Test fixtures — SQLite in-memory DB + fake Gemini (Constitution V:
no live MySQL, no real Gemini key)."""
from __future__ import annotations

import os

# Must be set before any app import (settings are lru_cached).
os.environ.setdefault("DATABASE_URL", "sqlite+aiosqlite://")
os.environ.setdefault("AUTO_CREATE_TABLES", "false")
os.environ.pop("GEMINI_API_KEY", None)

import httpx
import pytest
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine
from sqlalchemy.pool import StaticPool

from app.db.engine import get_session
from app.db.models import Base
from app.main import app
from app.schemas.itinerary import (
    ActivityPayload,
    CostTier,
    GeneratedItinerary,
    ItineraryDayPayload,
    Period,
)


@pytest.fixture
async def test_session_factory():
    engine = create_async_engine(
        "sqlite+aiosqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    factory = async_sessionmaker(engine, expire_on_commit=False)
    yield factory
    await engine.dispose()


@pytest.fixture
async def client(test_session_factory):
    async def override_get_session():
        async with test_session_factory() as session:
            yield session

    app.dependency_overrides[get_session] = override_get_session
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(
        transport=transport, base_url="http://test"
    ) as client:
        yield client
    app.dependency_overrides.pop(get_session, None)


def make_itinerary(days: int = 2) -> GeneratedItinerary:
    return GeneratedItinerary(
        days=[
            ItineraryDayPayload(
                day_index=i,
                date_label=f"Dia {i + 1}",
                theme=f"Tema do dia {i + 1}",
                activities=[
                    ActivityPayload(
                        position=p,
                        period=[Period.manha, Period.tarde, Period.noite][p % 3],
                        title=f"Atividade {p + 1}",
                        description="Sugestão de passeio para confirmar no local.",
                        location_hint="Centro",
                        cost_tier=CostTier.barato,
                    )
                    for p in range(3)
                ],
            )
            for i in range(days)
        ]
    )


def generate_request_body(days: int = 2) -> dict:
    return {
        "destination": "Lisboa, Portugal",
        "start_date": "2026-07-10",
        "end_date": f"2026-07-{10 + days - 1}",
        "preferences": {
            "budget": "moderado",
            "party": "casal",
            "pace": "equilibrado",
            "interests": ["gastronomia", "historia"],
        },
    }


DEVICE = {"X-Device-ID": "device-test-1"}
