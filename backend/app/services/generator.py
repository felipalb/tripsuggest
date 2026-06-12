"""Itinerary generation — prompt building + Gemini call + validation.

The prompt encodes Constitution Principle IV (grounded, honest generation):
suggestions framed as suggestions, no invented prices/addresses/booking
guarantees, PT-BR output.
"""
from __future__ import annotations

import logging
from typing import Protocol

from pydantic import ValidationError

from app.config import get_settings
from app.schemas.itinerary import GeneratedItinerary, GenerateItineraryRequest
from app.services.gemini import parse_json_lenient, pydantic_to_schema

log = logging.getLogger(__name__)

_PT_WEEKDAYS = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]
_PT_MONTHS = [
    "jan", "fev", "mar", "abr", "mai", "jun",
    "jul", "ago", "set", "out", "nov", "dez",
]

SYSTEM_INSTRUCTION = """Você é um planejador de viagens experiente. Crie roteiros \
dia a dia personalizados em português do Brasil.

Regras obrigatórias:
- Respeite TODAS as preferências do viajante (orçamento, companhia, ritmo, interesses).
- Cada dia tem entre 2 e 4 atividades, distribuídas entre manhã, tarde e noite.
- Descrições são SUGESTÕES a confirmar: nunca invente preços exatos, endereços \
precisos, horários de funcionamento ou garantias de reserva.
- `location_hint` é um bairro/região real e conhecida do destino — nunca um \
endereço fabricado.
- Se o destino for pequeno, sugira opções regionais próximas em vez de inventar \
atrações.
- `cost_tier` reflete o nível de custo relativo (gratuito/barato/medio/caro) \
coerente com o orçamento do viajante.
- Responda SOMENTE com o JSON pedido."""


class GenerationError(Exception):
    """Gemini call failed or returned an unusable payload."""


class ItineraryClient(Protocol):
    """Seam for tests — anything with GeminiClient.generate's signature."""

    async def generate(self, **kwargs) -> dict: ...


def _date_label(day_offset: int, request: GenerateItineraryRequest) -> str:
    d = request.start_date.fromordinal(request.start_date.toordinal() + day_offset)
    return f"{_PT_WEEKDAYS[d.weekday()]}, {d.day} {_PT_MONTHS[d.month - 1]}"


def build_prompt(request: GenerateItineraryRequest) -> str:
    p = request.preferences
    labels = [
        f"  - day_index {i}: \"{_date_label(i, request)}\""
        for i in range(request.trip_days)
    ]
    return (
        f"Destino: {request.destination}\n"
        f"Período: {request.start_date.isoformat()} a {request.end_date.isoformat()} "
        f"({request.trip_days} dia(s))\n"
        f"Orçamento: {p.budget.value}\n"
        f"Companhia: {p.party.value}\n"
        f"Ritmo: {p.pace.value}\n"
        f"Interesses: {', '.join(i.value for i in p.interests)}\n\n"
        f"Gere exatamente {request.trip_days} dia(s) usando estes date_label:\n"
        + "\n".join(labels)
    )


class ItineraryGenerator:
    def __init__(self, client: ItineraryClient) -> None:
        self._client = client

    async def generate(self, request: GenerateItineraryRequest) -> GeneratedItinerary:
        settings = get_settings()
        try:
            result = await self._client.generate(
                model=settings.gemini_model_flash,
                system_instruction=SYSTEM_INSTRUCTION,
                contents=build_prompt(request),
                response_schema=pydantic_to_schema(GeneratedItinerary),
                temperature=settings.generation_temperature,
                max_output_tokens=settings.max_output_tokens,
            )
        except Exception as exc:  # noqa: BLE001 — provider errors become 502
            raise GenerationError(f"gemini call failed: {exc}") from exc

        try:
            payload = parse_json_lenient(result["text"])
            itinerary = GeneratedItinerary.model_validate(payload)
        except (ValueError, ValidationError) as exc:
            raise GenerationError(f"unusable gemini payload: {exc}") from exc

        if len(itinerary.days) != request.trip_days:
            log.warning(
                "gemini returned %d days for a %d-day trip — trimming/accepting",
                len(itinerary.days),
                request.trip_days,
            )
            itinerary.days = itinerary.days[: request.trip_days]
        return itinerary
