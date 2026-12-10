from app.conversation.provider import CandidateCoaching

MIN_STT_CONFIDENCE = 0.70
MIN_COACHING_CONFIDENCE = 0.75

# Minimum turns between coaching moments per feedbackPreference (FR-14)
PREFERENCE_TURN_INTERVAL = {
    "minimal": 3,
    "balanced": 2,
    "detailed": 1,
}


def should_deliver_coaching(
    candidate: CandidateCoaching | None,
    stt_confidence: float | None,
    proficiency_level: str,
    feedback_preference: str,
    turns_since_last_coaching: int,
) -> bool:
    """Apply Coaching Filter rules (BR-01..BR-06, FR-12, FR-14, FR-15).

    Returns True only if the candidate coaching passes uncertainty, level,
    and preference/frequency gates.
    """
    if candidate is None:
        return False

    # Uncertainty Gate (FR-15, BR-05)
    if (
        stt_confidence is None
        or stt_confidence < MIN_STT_CONFIDENCE
        or candidate.confidence < MIN_COACHING_CONFIDENCE
    ):
        return False

    # Level Gate (FR-12): Beginners receive foundational corrections only
    if proficiency_level == "beginner" and candidate.guidance_type == "naturalness_suggestion":
        return False

    # Preference & Frequency Gate (FR-14)
    if feedback_preference == "minimal" and candidate.feedback_area not in {
        "grammar",
        "communication_clarity",
    }:
        return False

    required_interval = PREFERENCE_TURN_INTERVAL.get(feedback_preference, 2)
    if turns_since_last_coaching < required_interval:
        return False

    return True
