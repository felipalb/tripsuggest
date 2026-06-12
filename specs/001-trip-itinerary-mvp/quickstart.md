# Quickstart — TripSuggest MVP

## Produção (já no ar)

API: `https://tripsuggest-api-338293225583.us-central1.run.app` (Cloud Run +
Cloud SQL, ver DECISIONS.md D-006). O app iOS já aponta para ela por padrão
(`API_BASE_URL` em `ios/project.yml`). Health check: `GET /api/v1/health`.
Redeploy:

```bash
gcloud run deploy tripsuggest-api --source backend \
  --project the-highers-prod --region us-central1   # demais flags preservadas da revisão anterior
```

## Backend (local, no Docker)

```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env            # set GEMINI_API_KEY; leave MySQL DSN for compose
pytest -q                       # green without MySQL or Gemini key
uvicorn app.main:app --reload   # http://localhost:8000/docs
```

Without `GEMINI_API_KEY`, `POST /api/v1/itineraries/generate` answers
`503 generation_unavailable`; everything else works (CRUD uses the DB only).

## Backend + MySQL (Docker)

```bash
cd infra
docker compose up --build       # mysql:8 (port 3306) + api (port 8000)
```

`mysql/init.sql` bootstraps the schema on first run. Healthcheck gates the API
until MySQL is ready.

## Smoke test

```bash
curl -s -X POST localhost:8000/api/v1/itineraries/generate \
  -H 'Content-Type: application/json' -H 'X-Device-ID: dev-test' \
  -d '{"destination":"Lisboa","start_date":"2026-07-10","end_date":"2026-07-12",
       "preferences":{"budget":"moderado","party":"casal","pace":"equilibrado",
       "interests":["gastronomia"]}}' | python3 -m json.tool
```

## iOS

```bash
cd ios
./bootstrap.sh                  # installs xcodegen if needed, generates the project
open TripSuggest.xcodeproj
```

- Run on an iOS 17+ simulator: planner → generate → fallback path hits the
  backend (`API_BASE_URL` in `project.yml`, defaults to `http://localhost:8000`).
- Run on an iOS 26+ simulator/device with Apple Intelligence: generation happens
  on-device for trips ≤ 5 days; the itinerary shows the "Gerado no dispositivo"
  badge.

Tests:

```bash
xcodebuild -project TripSuggest.xcodeproj -scheme TripSuggest \
  -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## Verification gates (run before claiming done)

```bash
python3 scripts/validate_harness.py
cd backend && pytest -q
cd ios && xcodebuild ... test   # as above
```
