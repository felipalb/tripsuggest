# Tech Debt Tracker

Known, accepted debt — ordered by priority. Add date + rationale when adding;
move resolved items to the bottom with the resolving commit.

## P1

- **No CI pipeline yet** (2026-06-11). Gates run locally
  (`validate_harness.py`, pytest, xcodebuild). Add GitHub Actions running the
  harness validator + backend tests on PR; iOS job needs a macOS runner.

## P2

- **DB password em env var do Cloud Run** (2026-06-11). A senha do MySQL vive
  em `--set-env-vars` (visível no console). Migrar para Secret Manager +
  `--set-secrets` quando houver mais um segredo.
- **DDL/ORM dual maintenance** (2026-06-11). `infra/mysql/init.sql` mirrors
  `backend/app/db/models.py` by hand. Consider Alembic migrations as the single
  source once schema churn starts.
- **No auth** (2026-06-11). Device-scoped trips only (D-004). Add Sign in with
  Apple when account features (sync, sharing) land.
- **Chunked on-device generation** (2026-06-11). Trips > 5 days always go to
  the cloud (research.md §R3). Per-day multi-turn local generation could raise
  the ceiling; needs latency budget work.

## P3

- **Per-request idempotency key UX** (2026-06-11). Key is per
  `ItineraryDetailViewModel` instance — correct for retry taps, but a
  regenerate-then-save of identical content creates a new row (acceptable).
- **`validation_error` message exposes raw Pydantic detail** (2026-06-11).
  Consider friendlier PT-BR field messages once the form grows.
