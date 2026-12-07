from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

ProficiencyLevel = Literal["beginner", "elementary", "intermediate", "upper_intermediate"]
FeedbackPreference = Literal["minimal", "balanced", "detailed"]


class CreateLearnerRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    native_language: str = Field(alias="nativeLanguage", min_length=1, max_length=80)
    proficiency_level: ProficiencyLevel = Field(alias="proficiencyLevel")
    interests: list[str] = Field(default_factory=list)
    feedback_preference: FeedbackPreference = Field(default="balanced", alias="feedbackPreference")

    model_config = ConfigDict(populate_by_name=True)


class LearnerResponse(BaseModel):
    id: UUID
    name: str
    native_language: str = Field(alias="nativeLanguage")
    target_language: str = Field(alias="targetLanguage")
    proficiency_level: str = Field(alias="proficiencyLevel")
    interests: list[str]
    feedback_preference: str = Field(alias="feedbackPreference")
    created_at: datetime = Field(alias="createdAt")

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class CreateLearnerResponse(BaseModel):
    learner: LearnerResponse
    token: str


class UpdateProfileRequest(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    proficiency_level: ProficiencyLevel | None = Field(default=None, alias="proficiencyLevel")
    interests: list[str] | None = None
    feedback_preference: FeedbackPreference | None = Field(default=None, alias="feedbackPreference")

    model_config = ConfigDict(populate_by_name=True)


class ProgressAggregateResponse(BaseModel):
    learner_id: UUID = Field(alias="learnerId")
    activity_measures: dict = Field(alias="activityMeasures")
    recurring_pattern_summary: list[dict] = Field(alias="recurringPatternSummary")
    strength_summary: str = Field(alias="strengthSummary")
    suggested_focus: str = Field(alias="suggestedFocus")
    updated_at: datetime = Field(alias="updatedAt")

    model_config = ConfigDict(from_attributes=True, populate_by_name=True)


class DashboardResponse(BaseModel):
    progress: ProgressAggregateResponse
    recent_topics: list[str] = Field(alias="recentTopics")

    model_config = ConfigDict(populate_by_name=True)


class FeedbackFlagRequest(BaseModel):
    target_type: Literal["coaching_moment", "recap"] = Field(alias="targetType")
    target_id: UUID = Field(alias="targetId")
    reason: str | None = None

    model_config = ConfigDict(populate_by_name=True)


class FeedbackFlagResponse(BaseModel):
    status: str = "recorded"
