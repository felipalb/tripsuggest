# TripSuggest — Agent Guide

TripSuggest is an AI travel planner: a SwiftUI iPhone app (MVVM + Clean
Architecture) that generates day-by-day itineraries on-device with Apple
Foundation Models (iOS 26+) and falls back to a FastAPI backend calling Gemini,
with trips persisted in MySQL. Treat this file as a routing table: read only
what is relevant, then follow the deeper docs linked below.

## Non-Negotiable Rules

1. Read [DECISIONS.md](DECISIONS.md), the constitution
   ([.specify/memory/constitution.md](.specify/memory/constitution.md)), and the
   active Spec Kit plan before edits. Current plan:
   [specs/001-trip-itinerary-mvp/plan.md](specs/001-trip-itinerary-mvp/plan.md).
2. Local-first AI with a single fallback edge: the only local→remote fallback
   lives in `GenerateItineraryUseCase`. All `FoundationModels` symbols stay in
   `ios/TripSuggest/Data/AI/` behind `#if canImport(FoundationModels)` +
   `@available(iOS 26.0, *)`.
3. Gemini model ids are production-pinned: `gemini-2.5-flash` only (see
   D-002). Gemini credentials exist only in backend env config — never in the
   app binary.
4. `ios/TripSuggest/Domain/` is pure Swift: no SwiftUI, FoundationModels,
   URLSession, or Data-layer imports. Backend layering is
   `routes → services → db`; routes never touch `app/db/models.py` directly.
5. Typed contracts at every boundary: Pydantic schemas ↔ Swift DTOs ↔
   `@Generable` structs. Contract changes update
   [specs/001-trip-itinerary-mvp/contracts/api.md](specs/001-trip-itinerary-mvp/contracts/api.md)
   and both sides in the same PR. Saves stay idempotent (`X-Idempotency-Key`).

## Repository Map

- [ARCHITECTURE.md](ARCHITECTURE.md) — domain map, layer rules, where new code goes.
- [docs/design-docs/index.md](docs/design-docs/index.md) — design docs catalogue.
- [docs/product-specs/index.md](docs/product-specs/index.md) — Spec Kit feature catalogue.
- [docs/exec-plans/active/index.md](docs/exec-plans/active/index.md) — active execution context.
- [docs/exec-plans/tech-debt-tracker.md](docs/exec-plans/tech-debt-tracker.md) — known debt.
- [docs/PRODUCT_SENSE.md](docs/PRODUCT_SENSE.md) — product principles and domain sensitivity.
- [docs/AI_ROUTING.md](docs/AI_ROUTING.md) — on-device/cloud routing guide (token budget, fallback).
- [.harness/config.yml](.harness/config.yml) — machine-readable harness metadata.

## Tech Stack

- iOS: Swift 5.10, SwiftUI, MVVM + Clean Architecture, Foundation Models
  (iOS 26 gated), XcodeGen, XCTest. Baseline iOS 17.
- Backend: Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2 async, MySQL 8
  (`aiomysql`), Gemini via `google-genai`, pytest.
- Infra: Docker Compose (`infra/`), schema bootstrap in `infra/mysql/init.sql`.
- Process: Spec Kit SDD in `specs/`, harness rules in `.harness/`, durable
  decisions in `DECISIONS.md`.

## Verification

Run the scope that matches your change before marking work complete:

```bash
python3 scripts/validate_harness.py
cd backend && .venv/bin/python -m pytest -q          # or: pytest -q
cd ios && ./bootstrap.sh                              # regenerates the project
cd ios && xcodebuild -project TripSuggest.xcodeproj -scheme TripSuggest \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.5' test
```

Backend tests must stay green with no live MySQL and no Gemini key.

## Code Organization

- `backend/app/routes/` owns HTTP boundaries; `schemas/` owns Pydantic
  contracts; `services/` owns Gemini, prompt building, and MySQL persistence;
  `db/` owns ORM rows and the session factory.
- `ios/TripSuggest/Domain/` owns entities, use cases, and seams;
  `Data/` implements them (AI generators, DTOs, network, repositories);
  `Presentation/` owns `@Observable` ViewModels and SwiftUI views;
  `App/AppContainer.swift` is the only composition root.
- `specs/` is the source of intended behavior — tests and docs point back to
  the relevant spec when a feature changes.
