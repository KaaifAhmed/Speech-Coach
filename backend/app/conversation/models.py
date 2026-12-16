import uuid
from datetime import datetime, timezone

from sqlalchemy import DateTime, ForeignKey, Integer, JSON, String, Text, Uuid
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


class ConversationSession(Base):
    __tablename__ = "conversation_sessions"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    learner_id: Mapped[uuid.UUID] = mapped_column(Uuid, nullable=False, index=True)
    title: Mapped[str | None] = mapped_column(String(255), nullable=True)
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    duration_seconds: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="active")

    coaching_moments: Mapped[list["CoachingMoment"]] = relationship(
        back_populates="session", cascade="all, delete-orphan"
    )
    recap: Mapped["ConversationRecap | None"] = relationship(
        back_populates="session", uselist=False, cascade="all, delete-orphan"
    )
    turns: Mapped[list["ConversationTurn"]] = relationship(
        back_populates="session",
        order_by="ConversationTurn.created_at",
        cascade="all, delete-orphan",
    )


class CoachingMoment(Base):
    __tablename__ = "coaching_moments"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    session_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("conversation_sessions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    feedback_area: Mapped[str] = mapped_column(String(64), nullable=False)
    guidance_type: Mapped[str] = mapped_column(String(64), nullable=False)
    guidance_summary: Mapped[str] = mapped_column(String(500), nullable=False)
    learner_level_context: Mapped[str] = mapped_column(String(64), nullable=False)
    shown_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)
    learner_feedback_status: Mapped[str] = mapped_column(String(64), nullable=False, default="none")

    session: Mapped["ConversationSession"] = relationship(back_populates="coaching_moments")


class ConversationRecap(Base):
    __tablename__ = "conversation_recaps"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    session_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("conversation_sessions.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    selected_improvement_summaries: Mapped[list[str]] = mapped_column(JSON, nullable=False)
    positive_observation: Mapped[str] = mapped_column(String(500), nullable=False)
    next_focus: Mapped[str] = mapped_column(String(500), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)

    session: Mapped["ConversationSession"] = relationship(back_populates="recap")


class ConversationTurn(Base):
    __tablename__ = "conversation_turns"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    session_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("conversation_sessions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    role: Mapped[str] = mapped_column(String(16), nullable=False)  # "learner" | "ai"
    text: Mapped[str] = mapped_column(Text, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=_utc_now)

    session: Mapped["ConversationSession"] = relationship(back_populates="turns")
