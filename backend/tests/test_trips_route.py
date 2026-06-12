"""CRUD /api/v1/trips — round-trip, idempotency, device isolation, delete."""
from __future__ import annotations

from tests.conftest import DEVICE, generate_request_body, make_itinerary

OTHER_DEVICE = {"X-Device-ID": "device-test-2"}


def trip_create_body(days: int = 2, source: str = "on_device") -> dict:
    body = generate_request_body(days)
    body["generation_source"] = source
    body["days"] = make_itinerary(days).model_dump(mode="json")["days"]
    return body


async def test_create_then_get_round_trip(client):
    create = await client.post(
        "/api/v1/trips", json=trip_create_body(2), headers=DEVICE
    )
    assert create.status_code == 201
    created = create.json()
    assert created["generation_source"] == "on_device"

    got = await client.get(f"/api/v1/trips/{created['id']}", headers=DEVICE)
    assert got.status_code == 200
    # SC-005: persisted content round-trips identically
    assert got.json()["days"] == created["days"]
    assert got.json()["preferences"]["interests"] == ["gastronomia", "historia"]


async def test_idempotent_create_replay(client):
    headers = {**DEVICE, "X-Idempotency-Key": "idem-abc-1"}

    first = await client.post(
        "/api/v1/trips", json=trip_create_body(), headers=headers
    )
    replay = await client.post(
        "/api/v1/trips", json=trip_create_body(), headers=headers
    )

    assert first.status_code == 201
    assert replay.status_code == 200
    assert replay.json()["id"] == first.json()["id"]

    listing = await client.get("/api/v1/trips", headers=DEVICE)
    assert len(listing.json()["trips"]) == 1


async def test_list_is_device_scoped_and_summarized(client):
    await client.post("/api/v1/trips", json=trip_create_body(2), headers=DEVICE)
    await client.post(
        "/api/v1/trips", json=trip_create_body(3, source="gemini"), headers=OTHER_DEVICE
    )

    mine = (await client.get("/api/v1/trips", headers=DEVICE)).json()["trips"]
    theirs = (await client.get("/api/v1/trips", headers=OTHER_DEVICE)).json()["trips"]

    assert len(mine) == 1 and len(theirs) == 1
    assert mine[0]["day_count"] == 2
    assert theirs[0]["generation_source"] == "gemini"


async def test_get_foreign_trip_is_404(client):
    created = (
        await client.post("/api/v1/trips", json=trip_create_body(), headers=DEVICE)
    ).json()

    resp = await client.get(f"/api/v1/trips/{created['id']}", headers=OTHER_DEVICE)

    assert resp.status_code == 404
    assert resp.json()["code"] == "trip_not_found"


async def test_delete_removes_trip(client):
    created = (
        await client.post("/api/v1/trips", json=trip_create_body(), headers=DEVICE)
    ).json()

    deleted = await client.delete(f"/api/v1/trips/{created['id']}", headers=DEVICE)
    assert deleted.status_code == 204

    assert (
        await client.get(f"/api/v1/trips/{created['id']}", headers=DEVICE)
    ).status_code == 404
    assert (
        await client.delete(f"/api/v1/trips/{created['id']}", headers=DEVICE)
    ).status_code == 404


async def test_create_rejects_day_with_too_few_activities(client):
    body = trip_create_body(1)
    body["days"][0]["activities"] = body["days"][0]["activities"][:1]  # < 2

    resp = await client.post("/api/v1/trips", json=body, headers=DEVICE)

    assert resp.status_code == 400
    assert resp.json()["code"] == "validation_error"
