# Completed — 001 Trip Itinerary MVP (2026-06-11)

**Summary**: Full MVP delivered in one pass: SDD artifacts, FastAPI + MySQL
backend with Gemini generation, SwiftUI app with on-device Foundation Models +
fallback routing, harness Levels 1–2.

## What shipped

- `specs/001-trip-itinerary-mvp/` — spec, plan, research, data-model,
  contracts, quickstart, tasks (all tasks T001–T031 done).
- Backend: generate endpoint (Gemini JSON mode), idempotent trip CRUD,
  MySQL schema + compose, 15 pytest tests (no live deps).
- iOS: Domain/Data/Presentation per Clean Architecture, `ItineraryRouter` +
  `LocalAIAvailability` (ported from TheHighers), planner/itinerary/home
  screens, 15 XCTest tests.
- Harness: AGENTS.md, ARCHITECTURE.md, DECISIONS.md, docs/, `.harness/*.yml`,
  `scripts/validate_harness.py`.

## Verification evidence (2026-06-11)

- `backend pytest -q` → 15 passed.
- `xcodebuild test` (iPhone 17, iOS 26.5) → 15 tests, 0 failures.
- `xcodebuild build` (iPhone 16, iOS 18.6) → succeeded (baseline gate, SC-004).
- `python3 scripts/validate_harness.py` → pass.

## Context for future agents

- The on-device size gate (5 days) is a calibrated guess — validate against
  real devices and update `ItineraryRouter.maxLocalTripDays` + docs together.
- `infra/mysql/init.sql` and `backend/app/db/models.py` are manually mirrored;
  any schema change touches both (enforced by review, not tooling, for now).
