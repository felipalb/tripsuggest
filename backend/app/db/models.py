"""SQLAlchemy ORM rows — trips, itinerary_days, activities.

Portable column types only (String/JSON/Date/DateTime): the identical mapping
runs against MySQL 8 in production and in-memory SQLite in tests. Enum-ness is
enforced by Pydantic at the boundary and by the MySQL DDL in
``infra/mysql/init.sql``.
"""
from __future__ import annotations

import datetime as dt
import uuid

from sqlalchemy import JSON, Date, DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


class Base(DeclarativeBase):
    pass


def _new_uuid() -> str:
    return str(uuid.uuid4())


def _utcnow() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)


class TripRow(Base):
    __tablename__ = "trips"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_new_uuid)
    device_id: Mapped[str] = mapped_column(String(64), index=True)
    destination: Mapped[str] = mapped_column(String(120))
    start_date: Mapped[dt.date] = mapped_column(Date)
    end_date: Mapped[dt.date] = mapped_column(Date)
    budget: Mapped[str] = mapped_column(String(20))
    party: Mapped[str] = mapped_column(String(20))
    pace: Mapped[str] = mapped_column(String(20))
    interests: Mapped[list] = mapped_column(JSON)
    generation_source: Mapped[str] = mapped_column(String(20))
    idempotency_key: Mapped[str | None] = mapped_column(
        String(64), nullable=True, unique=True
    )
    created_at: Mapped[dt.datetime] = mapped_column(DateTime, default=_utcnow)

    days: Mapped[list["ItineraryDayRow"]] = relationship(
        back_populates="trip",
        cascade="all, delete-orphan",
        order_by="ItineraryDayRow.day_index",
        lazy="selectin",
    )


class ItineraryDayRow(Base):
    __tablename__ = "itinerary_days"
    __table_args__ = (UniqueConstraint("trip_id", "day_index", name="uq_day"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    trip_id: Mapped[str] = mapped_column(
        ForeignKey("trips.id", ondelete="CASCADE"), index=True
    )
    day_index: Mapped[int] = mapped_column(Integer)
    date_label: Mapped[str] = mapped_column(String(40))
    theme: Mapped[str] = mapped_column(String(80))

    trip: Mapped[TripRow] = relationship(back_populates="days")
    activities: Mapped[list["ActivityRow"]] = relationship(
        back_populates="day",
        cascade="all, delete-orphan",
        order_by="ActivityRow.position",
        lazy="selectin",
    )


class ActivityRow(Base):
    __tablename__ = "activities"
    __table_args__ = (UniqueConstraint("day_id", "position", name="uq_activity"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    day_id: Mapped[int] = mapped_column(
        ForeignKey("itinerary_days.id", ondelete="CASCADE"), index=True
    )
    position: Mapped[int] = mapped_column(Integer)
    period: Mapped[str] = mapped_column(String(10))
    title: Mapped[str] = mapped_column(String(80))
    description: Mapped[str] = mapped_column(String(280))
    location_hint: Mapped[str] = mapped_column(String(120))
    cost_tier: Mapped[str] = mapped_column(String(10))

    day: Mapped[ItineraryDayRow] = relationship(back_populates="activities")
