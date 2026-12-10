import uuid
from datetime import datetime, timezone

from sqlalchemy import DateTime, ForeignKey, JSON, String, Uuid
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


class Learner(Base):
    __tablename__ = "learners"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    native_language: Mapped[str] = mapped_column(String(80), nullable=False)
    target_language: Mapped[str] = mapped_column(String(16), nullable=False, default="en")
    proficiency_level: Mapped[str] = mapped_column(String(32), nullable=False)
    interests: Mapped[list[str]] = mapped_column(JSON, nullable=False, default=list)
    feedback_preference: Mapped[str] = mapped_column(String(32), nullable=False, default="balanced")
    selected_avatar_id: Mapped[str] = mapped_column(String(64), nullable=False, default="avatar_1")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)

    progress: Mapped["ProgressAggregate | None"] = relationship(
        back_populates="learner", uselist=False, cascade="all, delete-orphan"
    )


class ProgressAggregate(Base):
    __tablename__ = "progress_aggregates"

    learner_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("learners.id", ondelete="CASCADE"), primary_key=True
    )
    activity_measures: Mapped[dict] = mapped_column(JSON, nullable=False)
    recurring_pattern_summary: Mapped[list[dict]] = mapped_column(JSON, nullable=False, default=list)
    strength_summary: Mapped[str] = mapped_column(String(500), nullable=False)
    suggested_focus: Mapped[str] = mapped_column(String(500), nullable=False)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)

    learner: Mapped["Learner"] = relationship(back_populates="progress")
