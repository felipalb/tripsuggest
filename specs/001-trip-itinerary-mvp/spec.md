# Feature Specification: AI Trip Itinerary Planner (MVP)

**Feature Branch**: `001-trip-itinerary-mvp`

**Created**: 2026-06-11

**Status**: Approved

**Input**: User description: "Planejador de viagens que cria roteiros com base nas
preferências do usuário, via AI local (Foundation Models quando possível; caso
contrário — iOS < 26 ou iPhones sem suporte — usar a API do Gemini Flash via
backend). Persistência em MySQL."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Generate a personalized itinerary (Priority: P1)

A traveler opens TripSuggest, fills in destination, travel dates, budget tier,
party size, pace, and interests, taps "Gerar roteiro", and receives a complete
day-by-day itinerary (morning/afternoon/evening activities with short
descriptions, neighborhood hints, and an estimated cost tier) in Brazilian
Portuguese. Generation runs on-device when the iPhone supports Apple
Intelligence (iOS 26+) and silently falls back to the backend Gemini service
otherwise — same screen, same result shape.

**Why this priority**: This is the product. Without generation there is nothing
to save, view, or refine.

**Independent Test**: On any simulator/device, fill the planner form and tap
generate; a full itinerary renders. Force the fallback (iOS 17 simulator) and
the same flow completes via the backend.

**Acceptance Scenarios**:

1. **Given** a valid planner form (destination + dates + preferences), **When**
   the user taps "Gerar roteiro", **Then** an itinerary with one section per trip
   day is displayed, each day containing 2–4 activities tagged with period
   (manhã/tarde/noite), and the result is labeled with its generation source.
2. **Given** a device where Foundation Models is unavailable (any reason),
   **When** the user generates, **Then** the app calls `POST /api/v1/itineraries/generate`
   and renders the backend result with no extra user action.
3. **Given** the on-device attempt throws mid-generation, **When** the failure
   occurs, **Then** the app falls back to the backend automatically and the user
   sees a single continuous loading state, never an error caused only by the
   local path.
4. **Given** a trip longer than the on-device token budget allows (> 5 days),
   **When** the user generates, **Then** the router skips the local attempt and
   goes straight to the backend.

---

### User Story 2 - Save and revisit trips (Priority: P2)

After generating an itinerary, the traveler saves it. Saved trips appear on the
home screen with destination, date range, and source badge; tapping one reopens
the full itinerary. Data persists in MySQL via the backend, so trips survive
reinstalls and are shared across the user's devices (keyed by device/user id).

**Why this priority**: Retention — a planner whose plans evaporate is a demo,
not a product. Depends on US1 output existing.

**Independent Test**: Generate (or stub) an itinerary, save it, kill the app,
relaunch — the trip is listed and opens with identical content.

**Acceptance Scenarios**:

1. **Given** a freshly generated itinerary, **When** the user taps "Salvar",
   **Then** `POST /api/v1/trips` persists it (idempotently via
   `X-Idempotency-Key`) and the home list shows the new trip.
2. **Given** saved trips exist, **When** the home screen loads, **Then**
   `GET /api/v1/trips` returns them ordered by creation date (newest first).
3. **Given** a saved trip, **When** the user deletes it, **Then** it disappears
   from the list and `GET` no longer returns it.

---

### User Story 3 - Transparent AI availability (Priority: P3)

A curious traveler can see why generation ran where it did: a small status row
in the planner explains on-device availability ("Disponível", "Requer iOS 26 ou
superior", "Este iPhone não suporta Apple Intelligence", …) and each itinerary
carries a "Gerado no dispositivo" / "Gerado na nuvem" badge.

**Why this priority**: Trust and debuggability; nice-to-have over P1/P2.

**Independent Test**: On an iOS 17 simulator the status row shows the os-too-old
reason; generated results show the cloud badge.

**Acceptance Scenarios**:

1. **Given** any device state, **When** the planner renders, **Then** the
   availability row shows the human-readable reason from the availability probe.
2. **Given** a completed generation, **When** the itinerary renders, **Then**
   the source badge matches the path actually used.

---

### Edge Cases

- End date before start date → form blocks submission with inline validation.
- Trip longer than 14 days → rejected at form level (scope cap for MVP).
- Backend unreachable AND local unavailable → user-facing retryable error state
  (the only legitimate dead end; must offer "Tentar novamente").
- Gemini returns malformed JSON → backend retries lenient parse, then 502 with
  typed error envelope; app shows retry state.
- Duplicate save taps → idempotency key prevents duplicate MySQL rows.
- Destination with no obvious attractions (e.g., tiny town) → model instructed
  to suggest regional/nearby options rather than inventing venues.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST collect destination, start/end dates, budget tier
  (econômico/moderado/conforto/luxo), party (sozinho/casal/família/amigos),
  pace (relaxado/equilibrado/intenso), and 1+ interests (gastronomia, cultura,
  natureza, vida noturna, compras, aventura, praia, história).
- **FR-002**: The system MUST generate a structured itinerary: per-day list with
  date label, theme, and 2–4 activities each having period, title, description
  (≤ 280 chars), location hint, and cost tier.
- **FR-003**: Generation MUST be routed local-first per Constitution Principle I,
  with the size gate skipping local for trips > 5 days.
- **FR-004**: The backend MUST expose `POST /api/v1/itineraries/generate`
  calling Gemini `gemini-2.5-flash` in JSON mode with a response schema mirroring
  the itinerary contract.
- **FR-005**: The backend MUST persist trips in MySQL 8 (tables: `trips`,
  `itinerary_days`, `activities`) and expose CRUD: create (idempotent), list,
  get, delete.
- **FR-006**: Every itinerary MUST record `generation_source` ∈
  {`on_device`, `gemini`} end-to-end (entity → DTO → MySQL row → UI badge).
- **FR-007**: Generated user-facing text MUST be Brazilian Portuguese.
- **FR-008**: The app MUST surface on-device availability state with
  human-readable reasons (PT-BR).
- **FR-009**: API errors MUST use a typed envelope `{code, message}`; the app
  MUST map them to retryable UI states.
- **FR-010**: Gemini credentials live only in backend env config; the iOS app
  MUST NOT embed any AI provider key.

### Key Entities

- **Trip**: id, destination, startDate, endDate, preferences, itinerary,
  generationSource, createdAt.
- **TravelPreferences**: budget tier, party, pace, interests[].
- **Itinerary**: ordered days[].
- **ItineraryDay**: index, dateLabel, theme, activities[].
- **Activity**: period (morning/afternoon/evening), title, description,
  locationHint, costTier.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A first-time user goes from app launch to a rendered itinerary in
  under 2 minutes of interaction (excluding model latency).
- **SC-002**: 100% of generation attempts end in either a rendered itinerary or
  a single retryable error state — no silent failures (verified by router tests
  covering every availability branch).
- **SC-003**: Backend test suite passes with no live MySQL and no Gemini key
  (fakes at both seams), and `pytest -q` runs green in CI.
- **SC-004**: The iOS project builds for the iOS 17 baseline with zero
  references to FoundationModels outside availability-gated files.
- **SC-005**: Saved trips round-trip byte-equal through MySQL (create → get
  returns the identical itinerary content).
