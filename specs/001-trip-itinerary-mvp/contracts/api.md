# REST Contract — TripSuggest API v1

Base path: `/api/v1`. All requests/responses JSON (UTF-8). Required header on
every endpoint: `X-Device-ID: <stable uuid>`. Errors use the envelope:

```json
{ "code": "string_machine_readable", "message": "human readable (PT-BR)" }
```

| HTTP | code examples |
|------|---------------|
| 400 | `validation_error` |
| 404 | `trip_not_found` |
| 502 | `generation_failed` (Gemini unrecoverable) |
| 503 | `generation_unavailable` (no API key configured) |

## POST /itineraries/generate

Generates an itinerary via Gemini (the cloud fallback path). Does NOT persist.

Request:
```json
{
  "destination": "Lisboa, Portugal",
  "start_date": "2026-07-10",
  "end_date": "2026-07-14",
  "preferences": {
    "budget": "moderado",
    "party": "casal",
    "pace": "equilibrado",
    "interests": ["gastronomia", "historia"]
  }
}
```

Response `200`:
```json
{
  "generation_source": "gemini",
  "days": [
    {
      "day_index": 0,
      "date_label": "Sex, 10 jul",
      "theme": "Alfama e miradouros",
      "activities": [
        {
          "position": 0,
          "period": "manha",
          "title": "Castelo de São Jorge",
          "description": "Comece pelo castelo com vista panorâmica...",
          "location_hint": "Alfama",
          "cost_tier": "medio"
        }
      ]
    }
  ]
}
```

Validation: `end_date ≥ start_date`; trip length ≤ 14 days; ≥ 1 interest.
Each day MUST have 2–4 activities. `date_label` PT-BR.

## POST /trips

Persists a trip (itinerary generated on-device OR via the endpoint above).
Idempotent via optional `X-Idempotency-Key` header (≤ 64 chars): replaying the
same key returns the original row with `200` instead of creating a duplicate
(first creation returns `201`).

Request: generate-request fields + `generation_source` + `days` (same shape as
generate response).

Response `201`/`200`:
```json
{
  "id": "9b2f...uuid",
  "destination": "Lisboa, Portugal",
  "start_date": "2026-07-10",
  "end_date": "2026-07-14",
  "preferences": { "budget": "moderado", "party": "casal", "pace": "equilibrado", "interests": ["gastronomia", "historia"] },
  "generation_source": "on_device",
  "created_at": "2026-06-11T18:00:00Z",
  "days": [ ... ]
}
```

## GET /trips

Lists trips for the calling device, newest first. Response `200`:
`{ "trips": [TripSummary] }` where TripSummary = trip fields without `days`,
plus `day_count`.

## GET /trips/{trip_id}

Full trip (with days). `404 trip_not_found` if absent or owned by another
device.

## DELETE /trips/{trip_id}

`204` on success; `404` as above. Cascades to days/activities.

## Gemini response schema (server-internal)

`POST /itineraries/generate` calls `gemini-2.5-flash` with
`response_mime_type=application/json` and `response_schema` derived from the
`GeneratedItinerary` Pydantic model (days/activities shape above, without
`generation_source`). Lenient JSON parsing (` ```json` fences, first balanced
block) is the last-resort recovery before `502 generation_failed`.

## Swift DTO mirror map

| Backend (Pydantic) | iOS (Codable) |
|---|---|
| `GenerateItineraryRequest` | `GenerateItineraryRequestDTO` |
| `GeneratedItinerary` | `ItineraryDTO` |
| `ItineraryDayPayload` | `ItineraryDayDTO` |
| `ActivityPayload` | `ActivityDTO` |
| `TripCreateRequest` | `TripCreateRequestDTO` |
| `TripResponse` / `TripSummary` | `TripDTO` / `TripSummaryDTO` |
| error envelope | `APIErrorDTO` |
