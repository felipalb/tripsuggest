-- TripSuggest schema bootstrap (authoritative DDL — mirrors backend/app/db/models.py;
-- spec: specs/001-trip-itinerary-mvp/data-model.md)

CREATE DATABASE IF NOT EXISTS tripsuggest
  DEFAULT CHARSET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE tripsuggest;

CREATE TABLE IF NOT EXISTS trips (
  id              CHAR(36) PRIMARY KEY,
  device_id       VARCHAR(64)  NOT NULL,
  destination     VARCHAR(120) NOT NULL,
  start_date      DATE         NOT NULL,
  end_date        DATE         NOT NULL,
  budget          ENUM('economico','moderado','conforto','luxo') NOT NULL,
  party           ENUM('sozinho','casal','familia','amigos')     NOT NULL,
  pace            ENUM('relaxado','equilibrado','intenso')       NOT NULL,
  interests       JSON         NOT NULL,
  generation_source ENUM('on_device','gemini') NOT NULL,
  idempotency_key VARCHAR(64)  NULL,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_trips_idempotency (idempotency_key),
  KEY idx_trips_device_created (device_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS itinerary_days (
  id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  trip_id    CHAR(36)    NOT NULL,
  day_index  INT         NOT NULL,
  date_label VARCHAR(40) NOT NULL,
  theme      VARCHAR(80) NOT NULL,
  UNIQUE KEY uq_day (trip_id, day_index),
  CONSTRAINT fk_day_trip FOREIGN KEY (trip_id) REFERENCES trips(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS activities (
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
