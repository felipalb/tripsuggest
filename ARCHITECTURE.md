# TripSuggest Architecture

**Summary**: Two deployables — a SwiftUI iPhone app and a FastAPI service —
joined by one typed REST contract. Itinerary generation is local-first
(Foundation Models on iOS 26+) with the backend Gemini path as the universal
fallback; MySQL owns persistence. Dependencies flow forward only.

## Key decisions (read these first)

1. **One canonical itinerary shape, three representations** — Pydantic schemas
   (`backend/app/schemas/`), Swift DTOs (`ios/TripSuggest/Data/DTOs/`), and
   `@Generable` structs (`ios/TripSuggest/Data/AI/LocalItineraryGenerator.swift`)
   mirror each other; the contract doc is
   `specs/001-trip-itinerary-mvp/contracts/api.md`.
2. **Single fallback edge** — only `GenerateItineraryUseCase` may fall back
   from local to remote. Routing policy (`ItineraryRouter`) is pure and fully
   unit-tested.
3. **iOS Clean Architecture** — `Domain` knows nothing about frameworks;
   `Data` implements Domain seams; `Presentation` consumes use cases;
   `AppContainer` binds everything.
4. **Backend layering** — `routes → services → db`. Schemas are the only
   cross-layer currency; routes never import ORM rows.

## Domain map (vertical slices)

| Domain | What it owns | Backend | iOS |
|--------|--------------|---------|-----|
| itinerary-generation | preferences → itinerary via AI (both paths) | `services/gemini.py`, `services/generator.py`, `routes/itineraries.py`, `schemas/itinerary.py` | `Data/AI/*`, `Domain/UseCases/GenerateItineraryUseCase.swift`, `Presentation/Planner/*`, `Presentation/Itinerary/*` |
| trip-library | saving, listing, revisiting trips | `services/trip_store.py`, `routes/trips.py`, `db/models.py`, `schemas/trip.py` | `Data/Repositories/*`, `Domain/UseCases/TripUseCases.swift`, `Presentation/Home/*` |

Cross-cutting concerns:

- **device-identity** — Keychain UUID, `X-Device-ID` scoping
  (`ios/TripSuggest/Data/Network/DeviceIdentity.swift`, header deps in routes).
- **gemini-provider** — model ids, retry, JSON mode
  (`backend/app/config.py`, `backend/app/services/gemini.py`).
- **error-envelope** — `{code, message}` end-to-end
  (`backend/app/errors.py`, `ios/TripSuggest/Data/Network/APIClient.swift`).

## Layer rules

```
iOS:     Domain  ←  Data  ←  Presentation      (arrows = "is depended on by")
                  ↑ AppContainer (composition root, App/)
Backend: schemas ← db ← services ← routes ← main.py
```

- `ios/TripSuggest/Domain/**` MUST NOT import SwiftUI, Observation,
  FoundationModels, Security, or anything from `Data/`/`Presentation/`.
- `FoundationModels` may be imported ONLY in
  `Data/AI/LocalAIAvailability.swift` and `Data/AI/LocalItineraryGenerator.swift`,
  always behind `#if canImport(FoundationModels)`.
- `backend/app/routes/**` MUST NOT import `app.db.models`; persistence flows
  through `services/trip_store.py`.
- New cross-cutting needs enter through explicit constructor injection in
  `AppContainer` (iOS) or FastAPI dependencies (backend) — never globals.

## Where new code goes

- New itinerary fields → update `schemas/itinerary.py` + DTOs + `@Generable`
  structs + `contracts/api.md` + `infra/mysql/init.sql` + `db/models.py`
  together, with mapping tests on both sides.
- New screen → `Presentation/<Feature>/` (View + ViewModel), use cases in
  Domain, data access via a Domain seam implemented in `Data/`.
- New AI provider → implement `ItineraryGenerating` in `Data/AI/` (iOS) or a
  client with `GeminiClient`'s surface (backend); wire in `AppContainer` /
  `get_generator`. Routing changes go in `ItineraryRouter` with tests.

## Pointers

- Spec: [specs/001-trip-itinerary-mvp/spec.md](specs/001-trip-itinerary-mvp/spec.md)
- Routing deep-dive: [docs/AI_ROUTING.md](docs/AI_ROUTING.md)
- Data model + DDL: [specs/001-trip-itinerary-mvp/data-model.md](specs/001-trip-itinerary-mvp/data-model.md)
