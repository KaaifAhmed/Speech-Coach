from uuid import UUID

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.auth import get_current_learner_id
from app.database import get_db
from app.profile import service
from app.profile.schemas import (
    CreateLearnerRequest,
    CreateLearnerResponse,
    DashboardResponse,
    FeedbackFlagRequest,
    FeedbackFlagResponse,
    LearnerResponse,
    ProgressAggregateResponse,
    UpdateProfileRequest,
)

router = APIRouter(tags=["profile"])


@router.post("/api/learners", response_model=CreateLearnerResponse, status_code=status.HTTP_201_CREATED)
def register_learner(
    body: CreateLearnerRequest,
    db: Session = Depends(get_db),
) -> CreateLearnerResponse:
    learner, token = service.create_learner(db, body)
    return CreateLearnerResponse(
        learner=LearnerResponse.model_validate(learner),
        token=token,
    )


@router.get("/api/profile", response_model=LearnerResponse)
def get_profile(
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> LearnerResponse:
    learner = service.get_profile(db, learner_id)
    return LearnerResponse.model_validate(learner)


@router.patch("/api/profile", response_model=LearnerResponse)
def update_profile(
    body: UpdateProfileRequest,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> LearnerResponse:
    learner = service.update_profile(db, learner_id, body)
    return LearnerResponse.model_validate(learner)


@router.get("/api/dashboard", response_model=DashboardResponse)
def get_dashboard(
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> DashboardResponse:
    progress, recent_topics = service.get_dashboard(db, learner_id)
    return DashboardResponse(
        progress=ProgressAggregateResponse.model_validate(progress),
        recentTopics=recent_topics,
    )


@router.post("/api/feedback-flags", response_model=FeedbackFlagResponse)
def flag_feedback(
    body: FeedbackFlagRequest,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> FeedbackFlagResponse:
    service.record_feedback_flag(db, learner_id, body)
    return FeedbackFlagResponse(status="recorded")
