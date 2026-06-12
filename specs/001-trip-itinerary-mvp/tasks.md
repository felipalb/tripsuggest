# Tasks: AI Trip Itinerary Planner (MVP)

**Input**: Design documents from `specs/001-trip-itinerary-mvp/`
**Prerequisites**: plan.md, research.md, data-model.md, contracts/api.md

**Organization**: Setup → Foundational → User Story 1 (P1) → User Story 2 (P2)
→ User Story 3 (P3) → Polish. `[P]` = parallelizable. `[USn]` = story tag.

## Phase 1: Setup

- [x] T001 Create repo scaffolding: `.specify/` (spec-kit), `.claude/skills/`
      (speckit-* + swift-ios-skills), `skills-lock.json`
- [x] T002 Write constitution `.specify/memory/constitution.md` (v1.0.0)
- [x] T003 Write spec/plan/research/data-model/contracts/quickstart for 001

## Phase 2: Foundational (blocking all stories)

- [x] T004 Backend skeleton: `backend/app/{main,config}.py`, requirements,
      `.env.example`, error envelope handler
- [x] T005 [P] DB layer: `backend/app/db/{engine,models}.py` (async SQLAlchemy,
      portable types for SQLite tests)
- [x] T006 [P] Schemas: `backend/app/schemas/{itinerary,trip}.py` (Pydantic v2,
      enums per data-model.md)
- [x] T007 [P] Infra: `infra/docker-compose.yml` + `infra/mysql/init.sql`,
      `backend/Dockerfile`
- [x] T008 iOS skeleton: `ios/project.yml` (XcodeGen, iOS 17 baseline),
      `bootstrap.sh`, `App/`, `Core/` (AppConfig, DesignSystem tokens)
- [x] T009 [P] iOS Domain layer: entities + repository protocols + use cases
      (pure Swift, no framework imports)

## Phase 3: User Story 1 — Generate itinerary (P1) 🎯 MVP

Backend (cloud path):
- [x] T010 [US1] Port Gemini client → `backend/app/services/gemini.py`
      (google-genai, tenacity retry, JSON mode, lenient parse, schema inliner)
- [x] T011 [US1] Generator service: prompt builder (PT-BR, grounded-generation
      rules) + `GeneratedItinerary` validation in `backend/app/services/generator.py`
- [x] T012 [US1] Route `POST /api/v1/itineraries/generate` in
      `backend/app/routes/itineraries.py` (503 without key, 502 on parse fail)
- [x] T013 [US1] Tests: fake Gemini client → route happy path, validation
      errors, 502/503 paths in `backend/tests/`

iOS (router + both paths):
- [x] T014 [US1] Port `LocalAIAvailability.swift` (probe, PT-BR reasons)
- [x] T015 [US1] `ItineraryRouter.swift` — availability + 5-day size gate
- [x] T016 [US1] [P] `LocalItineraryGenerator.swift` — @Generable schemas,
      iOS 26-gated, maps to Domain entities
- [x] T017 [US1] [P] Network layer: `APIClient`, DTOs mirroring contracts,
      `RemoteItineraryGenerator`
- [x] T018 [US1] `GenerateItineraryUseCase` — router decision, single fallback
      edge, source labeling
- [x] T019 [US1] Planner UI: `PlannerFormView` + ViewModel (validation: dates,
      ≤ 14 days, ≥ 1 interest) and generation loading state
- [x] T020 [US1] Itinerary UI: `ItineraryDetailView` + ViewModel (day sections,
      period icons, source badge)
- [x] T021 [US1] XCTest: router branch coverage (every availability state +
      size gate), DTO↔entity mapping round-trip, use-case fallback-on-throw

**Checkpoint**: full generation flow works on both paths.

## Phase 4: User Story 2 — Save & revisit (P2)

- [x] T022 [US2] Trip store service (create idempotent / list / get / delete)
      in `backend/app/services/trip_store.py`
- [x] T023 [US2] Routes `POST/GET/DELETE /api/v1/trips` in
      `backend/app/routes/trips.py` (device scoping, 404 envelope)
- [x] T024 [US2] Tests: round-trip create→get equality, idempotency replay,
      device isolation, delete cascade (SQLite)
- [x] T025 [US2] iOS `RemoteTripRepository` + `SaveTrip/FetchTrips/DeleteTrip`
      use cases + Keychain device-id provider
- [x] T026 [US2] Home UI: `TripListView` + ViewModel (list, empty state,
      delete, navigation to detail)

## Phase 5: User Story 3 — Availability transparency (P3)

- [x] T027 [US3] Availability row in planner (probe reason, PT-BR)
- [x] T028 [US3] Source badge on itinerary header + trip cards

## Phase 6: Polish & Harness

- [x] T029 Harness Level 1+2: `AGENTS.md`, `ARCHITECTURE.md`, `DECISIONS.md`,
      `docs/` tree, `.harness/*.yml`, `scripts/validate_harness.py`
- [x] T030 Verification sweep: validate_harness + pytest + (xcodebuild if host
      has Xcode); fix all failures
- [x] T031 README rewrite (product pitch + structure + quickstart pointer)

## Dependencies

- Phase 2 blocks everything; T010–T013 and T014–T021 are parallel tracks
  (backend vs iOS) within US1; US2 needs T005/T006; US3 needs T014/T020.

## Implementation strategy

MVP = Phases 1–3 (US1). US2/US3 are additive. Harness lands last so it
documents reality, but architecture boundaries were fixed in plan.md up front.
