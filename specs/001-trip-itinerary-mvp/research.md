# Phase 0 Research: AI Trip Itinerary Planner (MVP)

All unknowns from the Technical Context resolved below. Format: Decision /
Rationale / Alternatives considered.

## R1. On-device model integration

**Decision**: Apple Foundation Models via `SystemLanguageModel.default` +
`LanguageModelSession` with `@Generable` response types, compiled behind
`#if canImport(FoundationModels)` and `@available(iOS 26.0, *)`.

**Rationale**: First-party, free, private, offline. `@Generable` gives typed
guided generation — no JSON parsing on device. The availability enum
(`deviceNotEligible`, `appleIntelligenceNotEnabled`, `modelNotReady`) maps 1:1
to the UX reasons we must show (FR-008). Pattern already proven in TheHighers.

**Alternatives**: Core ML custom model (no instruction-following quality at this
size, large maintenance burden); MLX/llama.cpp embedding (app size +2–4 GB,
review risk) — both rejected.

## R2. Fallback model and call path

**Decision**: Gemini `gemini-2.5-flash` called from the backend through the
`google-genai` SDK in JSON mode (`response_mime_type=application/json` +
`response_schema` derived from the Pydantic itinerary schema). Configuration
ported from TheHighers (`vertex_model_flash = "gemini-2.5-flash"`, retry with
tenacity exponential backoff, lenient JSON parse as last resort).

**Rationale**: The user asked to copy TheHighers' Gemini configuration. Note:
"Gemini 4.5 Flash" does not exist as a model id; TheHighers production pins
`gemini-2.5-flash` ("the only Flash model available" per its AGENTS.md), so we
pin the same and keep the model id in env config for painless upgrades.
Backend-side calls keep the API key out of the app binary (FR-010).

**Alternatives**: Direct iOS → Gemini REST (leaks key, no server-side schema
enforcement, no MySQL persistence hook) — rejected. Vertex AI mode is supported
by the same client wrapper via env flags but Developer API key is the default
for local dev simplicity.

## R3. Routing policy (when to even try local)

**Decision**: Port TheHighers `AdaptationRouter` as `ItineraryRouter`:
availability probe first; if available, a size gate. Gate: trips of more than
5 days route `backendOnly(reason: .contentTooLarge)`. Heuristic: each day costs
roughly 450–600 output tokens (theme + 3 activities × ~45 tokens each + labels);
with ~1,200 tokens reserved for instructions + `@Generable` schema metadata and
prompt, 5 days ≈ 1,200 + 5 × 550 ≈ 3,950 of the 4,096-token window — the safe
ceiling.

**Rationale**: Empirically (TheHighers, jun/2026) overflowing the window costs
~10 s of doomed local attempt before the fallback kicks in; gating up front
saves it. Unlike TheHighers (input-heavy), TripSuggest is output-heavy, so the
gate keys on requested days, not input chars.

**Alternatives**: Always-try-local-and-catch (slower worst case), chunked
multi-turn local generation per day (doable later; complexity not justified
for MVP — recorded as future work in tech-debt tracker).

## R4. Database access & schema strategy

**Decision**: SQLAlchemy 2 async ORM with `aiomysql` driver; normalized tables
`trips` 1—N `itinerary_days` 1—N `activities`; `infra/mysql/init.sql` bootstraps
the same schema for compose; tests run the identical ORM against in-memory
SQLite (`aiosqlite`).

**Rationale**: Normalization keeps rows queryable (future filtering by
destination/date) versus a JSON blob; ORM keeps the SQLite test seam free
(Constitution V — no live MySQL in tests). `utf8mb4` for PT-BR + emoji.

**Alternatives**: JSON column for the whole itinerary (fast to ship, but
violates "MySQL as the database" spirit and blocks future queries); raw SQL
(loses the SQLite test seam) — rejected.

## R5. Idempotent saves

**Decision**: `X-Idempotency-Key` header on `POST /api/v1/trips`; unique column
in `trips`; on conflict return the existing row with 200.

**Rationale**: TheHighers non-negotiable rule #4; mobile retry loops otherwise
duplicate trips.

## R6. iOS concurrency & state

**Decision**: Swift Concurrency end-to-end (`async/await`), ViewModels
`@MainActor @Observable` (iOS 17 Observation framework), navigation via
`NavigationStack` with typed routes.

**Rationale**: Apple-recommended modern stack at our baseline; `@Observable`
avoids Combine boilerplate; aligns with swift-concurrency/swiftui-patterns
skills guidance.

## R7. Device identity without auth

**Decision**: Stable per-install UUID stored in Keychain, sent as `X-Device-ID`;
backend scopes trip queries by it.

**Rationale**: MVP needs persistence isolation without an auth feature. Keychain
survives reinstalls (best effort), upgrade path to real auth is additive.

**Alternatives**: Firebase Auth (TheHighers uses it; deferred — out of MVP
scope), no scoping (all devices see all trips — unacceptable).
