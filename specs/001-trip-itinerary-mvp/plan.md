# Implementation Plan: AI Trip Itinerary Planner (MVP)

**Branch**: `001-trip-itinerary-mvp` | **Date**: 2026-06-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-trip-itinerary-mvp/spec.md`

## Summary

Ship the TripSuggest MVP: a SwiftUI iPhone app (MVVM + Clean Architecture) that
generates personalized day-by-day travel itineraries. Generation is local-first
on Apple Foundation Models (iOS 26+, size-gated to the 4096-token context) and
falls back to a FastAPI backend that calls Gemini `gemini-2.5-flash` in JSON
mode. Trips persist in MySQL 8 through idempotent CRUD endpoints. The routing
pattern (availability probe + size gate + single fallback edge) is ported from
the proven TheHighers `AdaptationRouter`/`LocalAIAvailability` implementation.

## Technical Context

**Language/Version**: Swift 5.10 (iOS app), Python 3.12 (backend)
**Primary Dependencies**: SwiftUI, FoundationModels (gated), XcodeGen; FastAPI,
Pydantic v2, SQLAlchemy 2 (async), `google-genai`, `tenacity`, `aiomysql`
**Storage**: MySQL 8 (utf8mb4) — tables `trips`, `itinerary_days`, `activities`;
SQLite (aiosqlite) in-memory for tests
**Testing**: XCTest (router, mappers, view models); pytest + httpx ASGI client
(routes, services, gemini fakes)
**Target Platform**: iPhone, iOS 17 baseline (on-device AI at iOS 26+); backend
on any Docker host (compose file provided)
**Project Type**: Mobile + API (two top-level dirs: `ios/`, `backend/`)
**Performance Goals**: itinerary render < 30 s p95 including model latency;
backend generate endpoint < 20 s p95 (Gemini flash)
**Constraints**: on-device context 4096 tokens → local path only for trips
≤ 5 days; iOS holds no AI credentials; PT-BR output
**Scale/Scope**: single-user MVP, no auth (device-scoped `X-Device-ID` header);
3 screens (Home, Planner, Itinerary)

## Constitution Check

*Gate: verified against Constitution v1.0.0 before Phase 0 and after Phase 1.*

| Principle | Status | Evidence |
|-----------|--------|----------|
| I. Local-first AI w/ fallback | ✅ | `ItineraryRouter.decide` covers every availability branch + size gate; single fallback edge in `GenerateItineraryUseCase` |
| II. Clean Arch + MVVM | ✅ | `Domain/` is pure Swift; DI via `AppContainer`; ViewModels `@MainActor @Observable` |
| III. Typed contracts | ✅ | Pydantic schemas ↔ Swift DTOs ↔ `@Generable` structs; contract doc in `contracts/` |
| IV. Grounded generation | ✅ | Prompt constraints + source labeling end-to-end (FR-006) |
| V. SDD + gates | ✅ | This plan; gates: pytest (no live deps), xcodebuild test, validate_harness |

**Result**: PASS — no violations, no Complexity Tracking entries needed.

## Project Structure

### Documentation (this feature)

```
specs/001-trip-itinerary-mvp/
├── spec.md
├── plan.md              # This file
├── research.md          # Phase 0 decisions
├── data-model.md        # Entities + MySQL schema
├── quickstart.md        # Run & verify locally
├── contracts/
│   └── api.md           # REST contract (request/response shapes, errors)
└── tasks.md             # Phase 2 task breakdown
```

### Source Code (repository root)

```
backend/
├── app/
│   ├── main.py              # FastAPI app factory, CORS, error envelope
│   ├── config.py            # Settings (Gemini model ids, MySQL DSN) — TheHighers pattern
│   ├── db/
│   │   ├── engine.py        # Async engine/session factory
│   │   └── models.py        # SQLAlchemy ORM (trips, itinerary_days, activities)
│   ├── schemas/
│   │   ├── itinerary.py     # Itinerary contract (Pydantic, shared by API + Gemini schema)
│   │   └── trip.py          # Trip CRUD shapes + error envelope
│   ├── services/
│   │   ├── gemini.py        # GeminiClient (google-genai, retry, JSON mode) — ported
│   │   ├── generator.py     # Prompt build + schema + lenient parse → Itinerary
│   │   └── trip_store.py    # MySQL persistence + idempotency
│   └── routes/
│       ├── itineraries.py   # POST /api/v1/itineraries/generate
│       └── trips.py         # CRUD /api/v1/trips
├── tests/                   # pytest — fake Gemini, SQLite session
├── requirements.txt
├── Dockerfile
└── .env.example

infra/
├── docker-compose.yml       # mysql:8 + backend
└── mysql/init.sql           # Schema bootstrap (mirrors db/models.py)

ios/
├── project.yml              # XcodeGen
├── bootstrap.sh
├── TripSuggest/
│   ├── App/                 # TripSuggestApp, AppContainer (composition root)
│   ├── Core/                # DesignSystem, AppConfig, Logger, extensions
│   ├── Domain/
│   │   ├── Entities/        # Trip, Itinerary, ItineraryDay, Activity, TravelPreferences
│   │   ├── Repositories/    # TripRepositoryProtocol, ItineraryGenerating
│   │   └── UseCases/        # GenerateItinerary, SaveTrip, FetchTrips, DeleteTrip
│   ├── Data/
│   │   ├── AI/
│   │   │   ├── ItineraryRouter.swift        # local-first decision (ported)
│   │   │   ├── LocalAIAvailability.swift    # availability probe (ported)
│   │   │   ├── LocalItineraryGenerator.swift# FoundationModels @Generable (iOS 26)
│   │   │   └── RemoteItineraryGenerator.swift# backend generate endpoint
│   │   ├── DTOs/            # Codable mirrors of backend schemas
│   │   ├── Network/         # APIClient, Endpoint, APIError
│   │   └── Repositories/    # RemoteTripRepository
│   └── Presentation/
│       ├── Home/            # TripListView + ViewModel
│       ├── Planner/         # PlannerFormView + ViewModel (+ availability row)
│       └── Itinerary/       # ItineraryDetailView + ViewModel
└── TripSuggestTests/        # Router, mapper, use-case tests (XCTest)
```

**Structure Decision**: Mobile + API split (`ios/` + `backend/` + `infra/`),
mirroring the TheHighers layout the team already navigates well.

## Complexity Tracking

*No constitution violations — table intentionally empty.*
