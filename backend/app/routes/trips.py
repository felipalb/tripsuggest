"""CRUD /api/v1/trips — device-scoped, idempotent create."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Header, Response
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.engine import get_session
from app.errors import trip_not_found
from app.schemas.trip import TripCreateRequest, TripListResponse, TripResponse
from app.services import trip_store

router = APIRouter(prefix="/api/v1/trips", tags=["trips"])


@router.post("", response_model=TripResponse, status_code=201)
async def create_trip(
    payload: TripCreateRequest,
    response: Response,
    x_device_id: str = Header(alias="X-Device-ID"),
    x_idempotency_key: str | None = Header(default=None, alias="X-Idempotency-Key"),
    session: AsyncSession = Depends(get_session),
) -> TripResponse:
    trip, created = await trip_store.create_trip(
        session,
        device_id=x_device_id,
        payload=payload,
        idempotency_key=x_idempotency_key,
    )
    if not created:
        response.status_code = 200
    return trip


@router.get("", response_model=TripListResponse)
async def list_trips(
    x_device_id: str = Header(alias="X-Device-ID"),
    session: AsyncSession = Depends(get_session),
) -> TripListResponse:
    return TripListResponse(
        trips=await trip_store.list_trips(session, device_id=x_device_id)
    )


@router.get("/{trip_id}", response_model=TripResponse)
async def get_trip(
    trip_id: str,
    x_device_id: str = Header(alias="X-Device-ID"),
    session: AsyncSession = Depends(get_session),
) -> TripResponse:
    trip = await trip_store.get_trip(session, device_id=x_device_id, trip_id=trip_id)
    if trip is None:
        raise trip_not_found()
    return trip


@router.delete("/{trip_id}", status_code=204)
async def delete_trip(
    trip_id: str,
    x_device_id: str = Header(alias="X-Device-ID"),
    session: AsyncSession = Depends(get_session),
) -> None:
    deleted = await trip_store.delete_trip(
        session, device_id=x_device_id, trip_id=trip_id
    )
    if not deleted:
        raise trip_not_found()
