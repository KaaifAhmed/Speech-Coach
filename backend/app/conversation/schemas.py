from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class ConversationSessionResponse(BaseModel):
    id: UUID
    learner_id: UUID = Field(alias="learnerId")
    title: str | None = None
    started_at: datetime = Field(alias="startedAt")
    ended_at: datetime | None = Field(default=None, alias="endedAt")
    duration_seconds: int = Field(alias="durationSeconds")
    status: str

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class StartSessionResponse(ConversationSessionResponse):
    greeting_text: str = Field(alias="greetingText")
    greeting_audio_base64: str = Field(alias="greetingAudioBase64")


class ConversationTurnResponse(BaseModel):
    id: UUID
    session_id: UUID = Field(alias="sessionId")
    role: str
    text: str
    created_at: datetime = Field(alias="createdAt")

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class CoachingMomentResponse(BaseModel):
    id: UUID
    session_id: UUID = Field(alias="sessionId")
    feedback_area: str = Field(alias="feedbackArea")
    guidance_type: str = Field(alias="guidanceType")
    guidance_summary: str = Field(alias="guidanceSummary")
    learner_level_context: str = Field(alias="learnerLevelContext")
    shown_at: datetime = Field(alias="shownAt")
    learner_feedback_status: str = Field(alias="learnerFeedbackStatus")

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class ConversationRecapResponse(BaseModel):
    id: UUID
    session_id: UUID = Field(alias="sessionId")
    selected_improvement_summaries: list[str] = Field(alias="selectedImprovementSummaries")
    positive_observation: str = Field(alias="positiveObservation")
    next_focus: str = Field(alias="nextFocus")
    created_at: datetime = Field(alias="createdAt")

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class Turn(BaseModel):
    role: Literal["learner", "ai"]
    text: str
