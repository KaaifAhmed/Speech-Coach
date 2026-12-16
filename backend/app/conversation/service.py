import base64
import logging
from datetime import datetime, timezone
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.conversation.audio_debug import save_debug_audio_dump
from app.conversation.models import CoachingMoment, ConversationRecap, ConversationSession, ConversationTurn
from app.conversation.provider import (
    CloudVoiceProvider,
    get_voice_provider,
    pcm_to_wav,
)
from app.conversation.session_manager import ephemeral_session_manager
from app.profile.service import get_learner_context, update_progress


logger = logging.getLogger(__name__)


def list_sessions(db: Session, learner_id: UUID) -> list[ConversationSession]:
    """Return previous and active sessions for the learner, newest first."""
    stmt = (
        select(ConversationSession)
        .where(ConversationSession.learner_id == learner_id)
        .order_by(ConversationSession.started_at.desc())
    )
    return list(db.scalars(stmt).all())


def list_session_turns(db: Session, session_id: UUID, learner_id: UUID) -> list[ConversationTurn]:
    """Return persisted turns for an owned session, ordered chronologically."""
    session = get_owned_session(db, session_id, learner_id)
    return list(session.turns)


async def start_session(
    db: Session, learner_id: UUID
) -> tuple[ConversationSession, str, str]:
    """Create a new active ConversationSession, generate an AI greeting, and persist it."""
    active_sessions = list(
        db.scalars(
            select(ConversationSession).where(
                ConversationSession.learner_id == learner_id,
                ConversationSession.status == "active",
            )
        ).all()
    )
    for active_session in active_sessions:
        await end_session(db, active_session.id, learner_id)

    session = ConversationSession(
        learner_id=learner_id,
        status="active",
    )
    db.add(session)
    db.flush()

    learner_ctx = get_learner_context(db, learner_id)
    provider = get_voice_provider()
    live_conversation = None
    persisted = False
    try:
        if isinstance(provider, CloudVoiceProvider):
            live_conversation = await provider.open_live_conversation(learner_ctx, [])
            greeting_prompt = (
                f"Greet {learner_ctx.name}, an {learner_ctx.proficiency_level} "
                f"English learner who is interested in "
                f"{', '.join(learner_ctx.interests)}. Open a natural conversation "
                "in one or two short, warm sentences."
            )
            greeting_result = await live_conversation.generate_text_response(
                greeting_prompt
            )
            greeting_text = greeting_result.output_text.strip()
            if not greeting_text or not greeting_result.audio_data:
                raise RuntimeError("Gemini Live did not return greeting text and audio.")
            greeting_audio = pcm_to_wav(greeting_result.audio_data)
        else:
            greeting_text, greeting_audio = await provider.generate_greeting_audio(
                learner_ctx
            )

        greeting_audio_b64 = base64.b64encode(greeting_audio).decode("ascii")

        db.add(ConversationTurn(session_id=session.id, role="ai", text=greeting_text))
        db.commit()
        db.refresh(session)

        ephemeral_session_manager.get_or_create(session.id)
        ephemeral_session_manager.append_turn(session.id, "ai", greeting_text)
        if live_conversation is not None:
            ephemeral_session_manager.set_live_conversation(
                session.id,
                live_conversation,
            )
        persisted = True
        return session, greeting_text, greeting_audio_b64
    finally:
        if live_conversation is not None and not persisted:
            await live_conversation.close()


def get_owned_session(db: Session, session_id: UUID, learner_id: UUID) -> ConversationSession:
    """Fetch a ConversationSession and verify ownership."""
    session = db.get(ConversationSession, session_id)
    if not session or session.learner_id != learner_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation session not found",
        )
    return session


async def end_session(db: Session, session_id: UUID, learner_id: UUID) -> ConversationRecap:
    """End an active session, generate ConversationRecap, discard ephemeral state, and notify Profile."""
    session = get_owned_session(db, session_id, learner_id)
    pending_live_conversation = ephemeral_session_manager.take_live_conversation(
        session.id
    )
    if pending_live_conversation is not None:
        await pending_live_conversation.close()

    if session.status == "completed" and session.recap is not None:
        ephemeral_session_manager.discard_session(session.id)
        return session.recap

    now = datetime.now(timezone.utc)
    started_at = session.started_at
    if started_at.tzinfo is None:
        started_at = started_at.replace(tzinfo=timezone.utc)

    session.ended_at = now
    session.duration_seconds = max(0, int((now - started_at).total_seconds()))
    session.status = "completed"
    if not session.title:
        learner_turns = [t.text.strip() for t in session.turns if t.role == "learner" and t.text.strip()]
        if learner_turns:
            words = learner_turns[0].split()
            snippet = " ".join(words[:6])
            session.title = f"{snippet}..." if len(words) > 6 else snippet
        else:
            session.title = f"Conversation ({started_at.strftime('%b %d')})"

    moments = list(session.coaching_moments)
    improvements = [m.guidance_summary for m in moments[:3]]
    if not improvements:
        improvements = ["Keep practicing full sentences to build fluency."]

    positive = "You stayed engaged throughout your conversation."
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
