"""Trip persistence — idempotent create, device-scoped reads, cascade delete."""
from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import ActivityRow, ItineraryDayRow, TripRow
from app.schemas.itinerary import ActivityPayload, ItineraryDayPayload
from app.schemas.trip import (
    TravelPreferencesOut,
    TripCreateRequest,
    TripResponse,
    TripSummary,
)


def _to_response(row: TripRow) -> TripResponse:
    return TripResponse(
        id=row.id,
        destination=row.destination,
        start_date=row.start_date,
        end_date=row.end_date,
        preferences=TravelPreferencesOut(
            budget=row.budget,
            party=row.party,
            pace=row.pace,
            interests=list(row.interests or []),
        ),
        generation_source=row.generation_source,
        created_at=row.created_at,
        days=[
            ItineraryDayPayload(
                day_index=day.day_index,
                date_label=day.date_label,
                theme=day.theme,
                activities=[
                    ActivityPayload(
                        position=act.position,
                        period=act.period,
                        title=act.title,
                        description=act.description,
                        location_hint=act.location_hint,
                        cost_tier=act.cost_tier,
                    )
                    for act in day.activities
                ],
            )
            for day in row.days
        ],
    )


def _to_summary(row: TripRow) -> TripSummary:
    return TripSummary(
        id=row.id,
        destination=row.destination,
        start_date=row.start_date,
        end_date=row.end_date,
        generation_source=row.generation_source,
        day_count=len(row.days),
        created_at=row.created_at,
    )


async def create_trip(
    session: AsyncSession,
    *,
    device_id: str,
    payload: TripCreateRequest,
    idempotency_key: str | None,
) -> tuple[TripResponse, bool]:
    """Returns (trip, created). Replaying an idempotency key returns the
    original row with created=False instead of inserting a duplicate."""
    if idempotency_key:
        existing = await session.scalar(
            select(TripRow).where(TripRow.idempotency_key == idempotency_key)
        )
        if existing is not None:
            return _to_response(existing), False

    row = TripRow(
        device_id=device_id,
        destination=payload.destination,
        start_date=payload.start_date,
        end_date=payload.end_date,
        budget=payload.preferences.budget.value,
        party=payload.preferences.party.value,
        pace=payload.preferences.pace.value,
        interests=[i.value for i in payload.preferences.interests],
        generation_source=payload.generation_source.value,
        idempotency_key=idempotency_key,
        days=[
            ItineraryDayRow(
                day_index=day.day_index,
                date_label=day.date_label,
                theme=day.theme,
                activities=[
                    ActivityRow(
                        position=act.position,
                        period=act.period.value,
                        title=act.title,
                        description=act.description,
                        location_hint=act.location_hint,
                        cost_tier=act.cost_tier.value,
                    )
                    for act in day.activities
                ],
            )
            for day in payload.days
        ],
    )
    session.add(row)
    await session.commit()
    await session.refresh(row)
    return _to_response(row), True


async def list_trips(session: AsyncSession, *, device_id: str) -> list[TripSummary]:
    rows = await session.scalars(
        select(TripRow)
        .where(TripRow.device_id == device_id)
        .order_by(TripRow.created_at.desc(), TripRow.id)
    )
    return [_to_summary(row) for row in rows]


async def get_trip(
    session: AsyncSession, *, device_id: str, trip_id: str
) -> TripResponse | None:
    row = await session.scalar(
        select(TripRow).where(TripRow.id == trip_id, TripRow.device_id == device_id)
    )
    return _to_response(row) if row is not None else None


async def delete_trip(
    session: AsyncSession, *, device_id: str, trip_id: str
) -> bool:
    row = await session.scalar(
        select(TripRow).where(TripRow.id == trip_id, TripRow.device_id == device_id)
    )
    if row is None:
        return False
    await session.delete(row)
    await session.commit()
    return True
