"""POST /api/v1/itineraries/generate — the cloud (Gemini) generation path."""
from __future__ import annotations

import logging

from fastapi import APIRouter, Depends, Header

from app.config import get_settings
from app.errors import generation_failed, generation_unavailable
from app.schemas.itinerary import (
    GenerateItineraryRequest,
    GenerationSource,
    ItineraryResponse,
)
from app.services.generator import GenerationError, ItineraryGenerator

log = logging.getLogger(__name__)

router = APIRouter(prefix="/api/v1/itineraries", tags=["itineraries"])


def get_generator() -> ItineraryGenerator:
    """Dependency seam — tests override this with a fake client."""
    if not get_settings().generation_configured:
        raise generation_unavailable()
    from app.services.gemini import get_client  # lazy: needs google-genai

    return ItineraryGenerator(client=get_client())


@router.post("/generate", response_model=ItineraryResponse)
async def generate_itinerary(
    request: GenerateItineraryRequest,
    x_device_id: str = Header(alias="X-Device-ID"),
    generator: ItineraryGenerator = Depends(get_generator),
) -> ItineraryResponse:
    log.info(
        "generate request device=%s destination=%s days=%d",
        x_device_id,
        request.destination,
        request.trip_days,
    )
    try:
        itinerary = await generator.generate(request)
    except GenerationError as exc:
        raise generation_failed(str(exc)) from exc
    return ItineraryResponse(
        generation_source=GenerationSource.gemini, days=itinerary.days
    )
