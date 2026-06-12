<!--
SYNC IMPACT REPORT
==================
Version change: (template) → 1.0.0
Bump rationale: Initial ratification for TripSuggest. All placeholder tokens replaced
with concrete project content. Subsequent edits follow semantic versioning (MAJOR for
backward-incompatible governance/principle changes, MINOR for added principles/sections,
PATCH for wording).

Modified principles: N/A (initial ratification)
Added sections:
  - Core Principles (I–V)
  - Tech Stack & Compliance Constraints
  - Development Workflow & Quality Gates
  - Governance
Removed sections: none

Templates requiring updates:
  - ✅ .specify/templates/plan-template.md — Constitution Check gate is principle-agnostic
  - ✅ .specify/templates/spec-template.md — no constitution references
  - ✅ .specify/templates/tasks-template.md — no constitution references

Follow-up TODOs: none
-->

# TripSuggest Constitution

## Core Principles

### I. Local-First AI with Graceful Fallback (NON-NEGOTIABLE)

Itinerary generation MUST attempt the on-device pipeline (Apple Foundation Models,
iOS 26+) first whenever `LocalAIAvailability` reports the model is ready AND the
request fits the on-device token budget. On ANY local failure (throw, guardrail
refusal, malformed output, context overflow) the caller MUST fall back to the
backend Gemini path transparently — the user is never blocked by AI availability
and never sees a dead end. Devices without Apple Intelligence (or running iOS < 26)
route straight to the backend. All `FoundationModels` symbols MUST stay behind
`#if canImport(FoundationModels)` + `@available(iOS 26.0, *)` so the iOS 17
baseline build remains clean.

Rationale: privacy and latency favor on-device generation, but availability is a
hardware/OS lottery. A router with a single, well-tested fallback edge keeps the
product universal without forking the feature set.

### II. Clean Architecture + MVVM with Forward-Only Dependencies

The iOS app is layered Domain → Data → Presentation. `Domain/` (entities, use
cases, repository protocols) MUST NOT import SwiftUI, SwiftData, FoundationModels,
or any networking type — pure Swift only. `Data/` implements Domain protocols.
`Presentation/` ViewModels are `@MainActor @Observable`, depend only on Domain
use cases, and Views bind to ViewModels without business logic. Dependencies are
injected through the composition root (`AppContainer`); no singletons reached from
Views. The backend mirrors this: `routes/` → `services/` → `db/` with Pydantic
schemas as the only cross-layer currency.

Rationale: agents (and humans) can only modify code safely when the dependency
direction is mechanical. Forward-only layering makes every change locally
verifiable and keeps the on-device/remote AI swap invisible above Domain.

### III. Typed Contracts at Every Boundary

Every boundary exchanges typed, versioned shapes: Pydantic models in
`backend/app/schemas/`, mirrored Swift `Codable` DTOs in `ios/TripSuggest/Data/DTOs/`,
`@Generable` structs for on-device generation, and `response_schema` JSON mode for
Gemini calls. Untyped dictionaries, `Any`, or free-form strings MUST NOT cross a
module boundary. When the backend contract changes, the matching DTO and the
contract doc in `specs/*/contracts/` change in the same PR.

Rationale: typed contracts are the single highest-leverage defense against silent
drift between three generation paths (on-device, Gemini, persisted MySQL rows)
that must produce the same itinerary shape.

### IV. Grounded, Honest Generation

Generated itineraries MUST respect the user's stated constraints (dates, budget
tier, party size, pace, interests) and MUST be labeled with their generation
source (`on_device` or `gemini`). The app MUST NOT present AI-suggested venues,
prices, or opening hours as verified facts — UI copy treats them as suggestions
to confirm. Prompts MUST forbid inventing exact prices or booking guarantees.

Rationale: a travel planner that hallucinates confidently ruins real trips.
Honest framing keeps trust while still delivering the magic of instant planning.

### V. Spec-Driven Development with Verification Gates

Every feature starts as a Spec Kit spec under `specs/###-name/` (spec → plan →
tasks) BEFORE implementation. Work is complete only when the matching verification
gates pass: `python3 scripts/validate_harness.py`, `cd backend && pytest -q`, and
`cd ios && xcodebuild … test` for iOS changes. Backend tests MUST NOT require a
live MySQL or a real Gemini key — fakes/SQLite cover the seams. Long-lived
decisions go to `DECISIONS.md`; specs are the source of intended behavior.

Rationale: in an agent-first repo, specs and gates are the steering wheel —
without them, generated code drifts from intent faster than review can catch.

## Tech Stack & Compliance Constraints

- **iOS**: Swift 5.10+, SwiftUI, MVVM + Clean Architecture, XcodeGen project,
  baseline iOS 17, Foundation Models gated at iOS 26. Follow Apple Human
  Interface Guidelines; accessibility labels on interactive elements.
- **On-device AI**: Apple Foundation Models (`SystemLanguageModel.default`),
  4096-token context — size-gate inputs before attempting local generation.
- **Remote AI**: Gemini `gemini-2.5-flash` via `google-genai` SDK from the
  backend only. iOS never holds Gemini credentials.
- **Backend**: Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2 async.
- **Database**: MySQL 8 (utf8mb4), accessed only via `backend/app/db/` —
  no raw SQL in routes or services.
- **Secrets**: never committed. `.env` files are gitignored; `.env.example`
  documents every variable.

## Development Workflow & Quality Gates

1. Spec Kit flow: `specify → clarify → plan → tasks → implement` per feature.
2. Harness rules in `.harness/` are binding; `scripts/validate_harness.py` must
   pass before any merge.
3. Commits are atomic and reference the spec (e.g., `feat(001): …`).
4. PT-BR is the canonical user-facing language of generated itineraries; code,
   identifiers, and docs are in English.

## Governance

This constitution supersedes ad-hoc practice. Amendments require a PR that updates
this file, bumps the semantic version in the Sync Impact Report, and adjusts any
dependent templates. Every plan.md MUST pass its Constitution Check gate against
the version current at the time of planning. Complexity that violates a principle
must be justified in the plan's Complexity Tracking table or rejected.

**Version**: 1.0.0 | **Ratified**: 2026-06-11 | **Last Amended**: 2026-06-11
