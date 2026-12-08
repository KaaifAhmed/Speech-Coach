from collections import Counter
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import create_access_token
from app.conversation.models import CoachingMoment, ConversationRecap, ConversationSession
from app.profile.models import Learner, ProgressAggregate
from app.profile.schemas import CreateLearnerRequest, FeedbackFlagRequest, UpdateProfileRequest


@dataclass(frozen=True)
class LearnerContext:
    """Minimal learner context exposed by the Profile Module to the Conversation Module."""

    learner_id: UUID
    name: str
    proficiency_level: str
    interests: list[str]
    feedback_preference: str


def create_learner(db: Session, req: CreateLearnerRequest) -> tuple[Learner, str]:
    """Create a new Learner and initial ProgressAggregate, returning (learner, jwt_token)."""
    learner = Learner(
        name=req.name,
        native_language=req.native_language,
        target_language="en",
        proficiency_level=req.proficiency_level,
        interests=req.interests,
        feedback_preference=req.feedback_preference,
    )
    db.add(learner)
    db.flush()

    progress = ProgressAggregate(
        learner_id=learner.id,
        activity_measures={
            "totalSessions": 0,
            "totalMinutes": 0,
            "sessionsThisWeek": 0,
            "minutesThisWeek": 0,
        },
        recurring_pattern_summary=[],
        strength_summary="Ready to start your first speaking session!",
        suggested_focus="Pick a topic you enjoy and speak naturally.",
    )
    db.add(progress)
    db.commit()
    db.refresh(learner)
    return learner, create_access_token(learner.id)


def get_profile(db: Session, learner_id: UUID) -> Learner:
    learner = db.get(Learner, learner_id)
    if not learner:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Learner profile not found")
    return learner


def update_profile(db: Session, learner_id: UUID, req: UpdateProfileRequest) -> Learner:
    learner = get_profile(db, learner_id)
    if req.name is not None:
        learner.name = req.name
    if req.proficiency_level is not None:
        learner.proficiency_level = req.proficiency_level
    if req.interests is not None:
        learner.interests = req.interests
    if req.feedback_preference is not None:
        learner.feedback_preference = req.feedback_preference
    db.commit()
    db.refresh(learner)
    return learner


def get_dashboard(db: Session, learner_id: UUID) -> tuple[ProgressAggregate, list[str]]:
    progress = db.get(ProgressAggregate, learner_id)
    if not progress:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Progress not found")
    stmt = (
        select(ConversationSession.topic_or_scenario)
        .where(ConversationSession.learner_id == learner_id)
        .order_by(ConversationSession.started_at.desc())
        .limit(5)
    )
    recent_topics = list(db.scalars(stmt).all())
    return progress, recent_topics


def record_feedback_flag(db: Session, learner_id: UUID, req: FeedbackFlagRequest) -> None:
    if req.target_type == "coaching_moment":
        moment = db.get(CoachingMoment, req.target_id)
        if not moment or moment.session.learner_id != learner_id:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Coaching moment not found")
        moment.learner_feedback_status = "unhelpful_or_inaccurate"
        db.commit()
        return

    recap = db.scalar(
        select(ConversationRecap)
        .join(ConversationSession)
        .where(
            ConversationSession.id == req.target_id,
            ConversationSession.learner_id == learner_id,
        )
    )
    if not recap:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Conversation recap not found")


def get_learner_context(db: Session, learner_id: UUID) -> LearnerContext:
    """Return learner context for the Conversation Module, with a safe fallback."""
    learner = db.get(Learner, learner_id)
    if learner:
        return LearnerContext(
            learner_id=learner.id,
            name=learner.name,
            proficiency_level=learner.proficiency_level,
            interests=list(learner.interests or []),
            feedback_preference=learner.feedback_preference,
        )
    return LearnerContext(
        learner_id=learner_id,
        name="Learner",
        proficiency_level="intermediate",
        interests=["travel", "technology", "daily life"],
        feedback_preference="balanced",
    )


def update_progress(
    db: Session,
    learner_id: UUID,
    duration_seconds: int,
    coaching_moments: list[Any],
) -> None:
    """Update ProgressAggregate on session completion (FR-22)."""
    progress = db.get(ProgressAggregate, learner_id)
    if not progress:
        return

    measures = dict(progress.activity_measures or {})
    added_minutes = max(1, round(duration_seconds / 60)) if duration_seconds > 0 else 0
    total_sessions = measures.get("totalSessions", 0) + 1
    total_minutes = measures.get("totalMinutes", 0) + added_minutes
    measures["totalSessions"] = total_sessions
    measures["totalMinutes"] = total_minutes
    measures["sessionsThisWeek"] = measures.get("sessionsThisWeek", 0) + 1
    measures["minutesThisWeek"] = measures.get("minutesThisWeek", 0) + added_minutes

    area_counts = Counter(
        {
            item["feedbackArea"]: item["count"]
            for item in (progress.recurring_pattern_summary or [])
            if "feedbackArea" in item and "count" in item
        }
    )
    for m in coaching_moments:
        area_counts[m.feedback_area] += 1

    pattern_summary = [
        {
            "feedbackArea": area,
            "count": count,
            "trendContext": f"{count} moments across {total_minutes} min spoken",
        }
        for area, count in area_counts.most_common()
    ]

    progress.activity_measures = measures
    progress.recurring_pattern_summary = pattern_summary
    progress.strength_summary = f"Completed {total_sessions} session(s) ({total_minutes} min spoken)."
    if pattern_summary:
        top_area = pattern_summary[0]["feedbackArea"].replace("_", " ")
        progress.suggested_focus = f"Continue practicing {top_area}."
    progress.updated_at = datetime.now(timezone.utc)
    db.commit()
