from datetime import datetime, timezone
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.conversation.models import CoachingMoment, ConversationRecap, ConversationSession
from app.conversation.session_manager import ephemeral_session_manager
from app.profile.service import get_learner_context, update_progress


def get_personalized_topics(db: Session, learner_id: UUID) -> list[str]:
    """Return curated topics personalized by learner interests & level, plus 'Open conversation'."""
    ctx = get_learner_context(db, learner_id)
    topics = [f"Talking about {interest}" for interest in ctx.interests[:4]]
    if ctx.proficiency_level in {"intermediate", "upper_intermediate", "advanced"}:
        topics.append("Sharing an opinion on a recent news story")
    else:
        topics.append("Ordering food at a cafe")
    topics.append("Open conversation")
    return topics


def start_session(db: Session, learner_id: UUID, topic_or_scenario: str) -> ConversationSession:
    """Create a new active ConversationSession and initialize ephemeral state."""
    session = ConversationSession(
        learner_id=learner_id,
        topic_or_scenario=topic_or_scenario,
        status="active",
    )
    db.add(session)
    db.commit()
    db.refresh(session)
    ephemeral_session_manager.get_or_create(session.id)
    return session


def get_owned_session(db: Session, session_id: UUID, learner_id: UUID) -> ConversationSession:
    """Fetch a ConversationSession and verify ownership."""
    session = db.get(ConversationSession, session_id)
    if not session or session.learner_id != learner_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation session not found",
        )
    return session


def end_session(db: Session, session_id: UUID, learner_id: UUID) -> ConversationRecap:
    """End an active session, generate ConversationRecap, discard ephemeral state, and notify Profile."""
    session = get_owned_session(db, session_id, learner_id)
    if session.status == "completed" and session.recap is not None:
        return session.recap

    now = datetime.now(timezone.utc)
    started_at = session.started_at
    if started_at.tzinfo is None:
        started_at = started_at.replace(tzinfo=timezone.utc)

    session.ended_at = now
    session.duration_seconds = max(0, int((now - started_at).total_seconds()))
    session.status = "completed"

    moments = list(session.coaching_moments)
    improvements = [m.guidance_summary for m in moments[:3]]
    if not improvements:
        improvements = ["Keep practicing full sentences to build fluency."]

    positive = (
        f"You stayed engaged throughout your '{session.topic_or_scenario}' conversation."
    )
    next_focus = (
        f"Practice {moments[0].feedback_area.replace('_', ' ')} in your next session."
        if moments
        else "Try expressing ideas with more detail in your next session."
    )

    recap = ConversationRecap(
        session_id=session.id,
        selected_improvement_summaries=improvements,
        positive_observation=positive,
        next_focus=next_focus,
    )
    db.add(recap)
    db.commit()
    db.refresh(recap)

    # Discard ephemeral audio & transcript (NFR-07)
    ephemeral_session_manager.discard_session(session.id)

    # Notify Profile Module to update ProgressAggregate
    update_progress(db, learner_id, session.duration_seconds, moments)
    return recap


def get_session_recap(db: Session, session_id: UUID, learner_id: UUID) -> ConversationRecap:
    """Fetch ConversationRecap for a completed session."""
    session = get_owned_session(db, session_id, learner_id)
    if session.recap is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation recap not found",
        )
    return session.recap
