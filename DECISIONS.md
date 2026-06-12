# Durable Technical Decisions

Long-lived decisions that survive individual specs. Add new entries at the top
with an id, date, and rationale; never delete — supersede.

## D-006 (2026-06-11) — Production runs on Cloud Run + Cloud SQL (the-highers-prod)

Service `tripsuggest-api` (Cloud Run, us-central1, scale-to-zero) + instance
`tripsuggest-mysql` (Cloud SQL MySQL 8, db-f1-micro) in the existing
`the-highers-prod` GCP project — reusing its enabled APIs and the default
compute SA (`roles/editor` covers Vertex + Cloud SQL). Gemini runs via Vertex
AI (`USE_VERTEX=true`), so no API key exists anywhere. DB connection uses the
Cloud SQL unix socket (`DATABASE_UNIX_SOCKET`); schema is created by the app
(`AUTO_CREATE_TABLES=true`). URL:
`https://tripsuggest-api-338293225583.us-central1.run.app`. Known quirk:
Google Frontend intercepts `/healthz` on `*.run.app` — use `/api/v1/health`.
Cost driver is the always-on Cloud SQL instance (~US$10/mês); delete
`tripsuggest-mysql` to stop it.

## D-005 (2026-06-11) — Tests never require live infrastructure

Backend tests run the identical SQLAlchemy mapping on in-memory SQLite
(`aiosqlite` + StaticPool) and fake the Gemini client at the
`get_generator`/`ItineraryClient` seams. iOS tests inject availability state
and spy generators. Rationale: Constitution V; CI and agents must be able to
verify work with zero credentials or services.

## D-004 (2026-06-11) — Device identity instead of auth (MVP)

Trips are scoped by a Keychain-persisted UUID sent as `X-Device-ID`. Real auth
(Sign in with Apple / Firebase) is deferred; the upgrade path is additive
(introduce a user id column alongside device_id). Rationale: research.md §R7.

## D-003 (2026-06-11) — Normalized MySQL schema, JSON only for value arrays

`trips` 1—N `itinerary_days` 1—N `activities`; the single JSON column is
`trips.interests` (a value-object array never filtered server-side). ORM uses
portable column types so the same mapping runs on SQLite in tests. The
authoritative DDL lives in `infra/mysql/init.sql` and must stay in sync with
`backend/app/db/models.py`. Rationale: research.md §R4.

## D-002 (2026-06-11) — Gemini Flash is pinned to `gemini-2.5-flash`

Configuration ported from TheHighers, whose production project returns 404 for
other Flash families. The user-requested "Gemini 4.5 Flash" does not exist as a
model id; `gemini-2.5-flash` is the production-safe Flash model. The id lives
in env config (`GEMINI_MODEL_FLASH`) so upgrades are a config change, not a
code change. Banned in code: `gemini-1.5*`, `gemini-2.0*`.

## D-001 (2026-06-11) — Local-first AI with a single fallback edge

On-device generation (Apple Foundation Models) runs first when available and
the trip fits the 4096-token context (≤ 5 days). Any local failure falls back
to the backend Gemini path inside `GenerateItineraryUseCase` — nowhere else.
Devices without Apple Intelligence route straight to the backend. The size
gate threshold is documented in `docs/AI_ROUTING.md` and
`specs/001-trip-itinerary-mvp/research.md` §R3; recalibrate it with empirical
data before changing.
