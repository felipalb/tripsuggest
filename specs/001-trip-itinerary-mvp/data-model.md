# Data Model: AI Trip Itinerary Planner (MVP)

One canonical shape, three representations kept in lockstep (Constitution III):
Swift Domain entities, Pydantic schemas, MySQL rows.

## Entities

### TravelPreferences
| Field | Type | Constraints |
|-------|------|-------------|
| budget | enum `budget_tier` | `economico \| moderado \| conforto \| luxo` |
| party | enum `party_type` | `sozinho \| casal \| familia \| amigos` |
| pace | enum `pace` | `relaxado \| equilibrado \| intenso` |
| interests | [enum `interest`] | ≥ 1 of `gastronomia, cultura, natureza, vida_noturna, compras, aventura, praia, historia` |

### Trip
| Field | Type | Constraints |
|-------|------|-------------|
| id | UUID (string pk) | server-generated |
| device_id | string(64) | indexed; scopes queries |
| destination | string(120) | non-empty |
| start_date / end_date | date | `end ≥ start`; `end − start ≤ 13` (≤ 14 days) |
| preferences | TravelPreferences | embedded (columns on `trips`) |
| generation_source | enum | `on_device \| gemini` |
| idempotency_key | string(64) nullable | unique when present |
| created_at | datetime | server default |
| itinerary | Itinerary | 1—N days |

### Itinerary / ItineraryDay
| Field | Type | Constraints |
|-------|------|-------------|
| day_index | int | 0-based, unique per trip |
| date_label | string(40) | e.g. "Sáb, 14 jun" |
| theme | string(80) | day headline |
| activities | [Activity] | 2–4 items |

### Activity
| Field | Type | Constraints |
|-------|------|-------------|
| position | int | 0-based order within day |
| period | enum | `manha \| tarde \| noite` |
| title | string(80) | non-empty |
| description | string(280) | suggestion-framed PT-BR |
| location_hint | string(120) | neighborhood/area, never a fabricated address |
| cost_tier | enum | `gratuito \| barato \| medio \| caro` |

## State & Lifecycle

```
PlannerForm ──validate──▶ GenerationRequest ──router──▶ on_device │ gemini
     ▲                                                        │
     └────────── retryable error (both paths failed) ◀────────┤
                                                              ▼
                                              Itinerary (unsaved, badged)
                                                              │ save (idempotent)
                                                              ▼
                                              Trip row in MySQL ──list/get/delete
```

## MySQL Schema (authoritative DDL in `infra/mysql/init.sql`)

```sql
CREATE TABLE trips (
  id              CHAR(36) PRIMARY KEY,
  device_id       VARCHAR(64)  NOT NULL,
  destination     VARCHAR(120) NOT NULL,
  start_date      DATE         NOT NULL,
  end_date        DATE         NOT NULL,
  budget          ENUM('economico','moderado','conforto','luxo') NOT NULL,
  party           ENUM('sozinho','casal','familia','amigos')     NOT NULL,
  pace            ENUM('relaxado','equilibrado','intenso')       NOT NULL,
  interests       JSON         NOT NULL,            -- array of interest enums
  generation_source ENUM('on_device','gemini')      NOT NULL,
  idempotency_key VARCHAR(64)  NULL,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_trips_idempotency (idempotency_key),
  KEY idx_trips_device_created (device_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE itinerary_days (
  id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  trip_id    CHAR(36)    NOT NULL,
  day_index  INT         NOT NULL,
  date_label VARCHAR(40) NOT NULL,
  theme      VARCHAR(80) NOT NULL,
  UNIQUE KEY uq_day (trip_id, day_index),
  CONSTRAINT fk_day_trip FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE activities (
  id            BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  day_id        BIGINT UNSIGNED NOT NULL,
  position      INT          NOT NULL,
  period        ENUM('manha','tarde','noite') NOT NULL,
  title         VARCHAR(80)  NOT NULL,
  description   VARCHAR(280) NOT NULL,
  location_hint VARCHAR(120) NOT NULL,
  cost_tier     ENUM('gratuito','barato','medio','caro') NOT NULL,
  UNIQUE KEY uq_activity (day_id, position),
  CONSTRAINT fk_activity_day FOREIGN KEY (day_id) REFERENCES itinerary_days(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```

Notes:
- `interests` is the one JSON column — a value-object array we never filter on
  server-side in MVP; everything queryable is a real column.
- ORM models in `backend/app/db/models.py` use portable types (`String`/`JSON`)
  so the identical mapping runs on SQLite in tests; enum validation happens in
  Pydantic, CHECK-level enforcement in MySQL DDL.
