"""POST /api/v1/itineraries/generate — happy path, validation, 502/503."""
from __future__ import annotations

import pytest

from app.routes.itineraries import get_generator
from app.main import app
from app.services.generator import GenerationError, ItineraryGenerator
from tests.conftest import DEVICE, generate_request_body, make_itinerary


class FakeGenerator:
    def __init__(self, result=None, error: Exception | None = None):
        self.result = result
        self.error = error
        self.requests = []

    async def generate(self, request):
        self.requests.append(request)
        if self.error:
            raise self.error
        return self.result


@pytest.fixture
def use_fake_generator():
    def _install(fake):
        app.dependency_overrides[get_generator] = lambda: fake

    yield _install
    app.dependency_overrides.pop(get_generator, None)


async def test_generate_happy_path(client, use_fake_generator):
    fake = FakeGenerator(result=make_itinerary(days=2))
    use_fake_generator(fake)

    resp = await client.post(
        "/api/v1/itineraries/generate", json=generate_request_body(2), headers=DEVICE
    )

    assert resp.status_code == 200
    body = resp.json()
    assert body["generation_source"] == "gemini"
    assert len(body["days"]) == 2
    assert body["days"][0]["activities"][0]["period"] == "manha"
    # the validated request reached the generator
    assert fake.requests[0].destination == "Lisboa, Portugal"


async def test_generate_rejects_inverted_dates(client, use_fake_generator):
    # Fake generator installed so the 503 credential check (resolved alongside
    # body validation) can't mask the 400 we are asserting on.
    use_fake_generator(FakeGenerator(result=make_itinerary()))
    body = generate_request_body(2)
    body["start_date"], body["end_date"] = body["end_date"], body["start_date"]

    resp = await client.post(
        "/api/v1/itineraries/generate", json=body, headers=DEVICE
    )

    assert resp.status_code == 400
    assert resp.json()["code"] == "validation_error"


async def test_generate_rejects_trip_over_14_days(client, use_fake_generator):
    use_fake_generator(FakeGenerator(result=make_itinerary()))
    body = generate_request_body(2)
    body["start_date"], body["end_date"] = "2026-07-01", "2026-07-20"

    resp = await client.post(
        "/api/v1/itineraries/generate", json=body, headers=DEVICE
    )

    assert resp.status_code == 400


async def test_generate_requires_device_header(client, use_fake_generator):
    use_fake_generator(FakeGenerator(result=make_itinerary()))

    resp = await client.post(
        "/api/v1/itineraries/generate", json=generate_request_body(2)
    )

    assert resp.status_code == 400  # missing X-Device-ID → validation envelope


async def test_generate_503_without_credentials(client):
    # No override: real dependency sees no GEMINI_API_KEY (cleared in conftest).
    resp = await client.post(
        "/api/v1/itineraries/generate", json=generate_request_body(2), headers=DEVICE
    )

    assert resp.status_code == 503
    assert resp.json()["code"] == "generation_unavailable"


async def test_generate_502_on_generation_error(client, use_fake_generator):
    use_fake_generator(FakeGenerator(error=GenerationError("model exploded")))

    resp = await client.post(
        "/api/v1/itineraries/generate", json=generate_request_body(2), headers=DEVICE
    )

    assert resp.status_code == 502
    assert resp.json()["code"] == "generation_failed"


# --- ItineraryGenerator service-level behavior (fake low-level client) ---


class FakeGeminiClient:
    def __init__(self, text: str):
        self.text = text
        self.calls = []

    async def generate(self, **kwargs):
        self.calls.append(kwargs)
        return {"text": self.text, "usage": {}}


async def test_generator_parses_fenced_json():
    itinerary = make_itinerary(days=1)
    fenced = f"```json\n{itinerary.model_dump_json()}\n```"
    gen = ItineraryGenerator(client=FakeGeminiClient(fenced))

    from app.schemas.itinerary import GenerateItineraryRequest

    result = await gen.generate(
        GenerateItineraryRequest.model_validate(generate_request_body(1))
    )

    assert len(result.days) == 1
    assert result.days[0].theme == "Tema do dia 1"


async def test_generator_trims_extra_days():
    gen = ItineraryGenerator(
        client=FakeGeminiClient(make_itinerary(days=4).model_dump_json())
    )

    from app.schemas.itinerary import GenerateItineraryRequest

    result = await gen.generate(
        GenerateItineraryRequest.model_validate(generate_request_body(2))
    )

    assert len(result.days) == 2


async def test_generator_raises_on_garbage():
    gen = ItineraryGenerator(client=FakeGeminiClient("desculpe, não consegui"))

    from app.schemas.itinerary import GenerateItineraryRequest

    with pytest.raises(GenerationError):
        await gen.generate(
            GenerateItineraryRequest.model_validate(generate_request_body(1))
        )
