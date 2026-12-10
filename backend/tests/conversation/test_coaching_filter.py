from app.conversation.coaching_filter import should_deliver_coaching
from app.conversation.provider import CandidateCoaching, GEMINI_LIVE_STT_CONFIDENCE_PROXY


def _candidate(
    area: str = "grammar",
    guidance_type: str = "correction",
    confidence: float = 0.90,
) -> CandidateCoaching:
    return CandidateCoaching(
        feedback_area=area,
        guidance_type=guidance_type,
        guidance_summary="Test guidance",
        confidence=confidence,
    )


def test_uncertainty_gate_suppresses_low_stt_confidence():
    assert not should_deliver_coaching(_candidate(), 0.69, "intermediate", "balanced", 5)


def test_uncertainty_gate_suppresses_unknown_stt_confidence():
    assert not should_deliver_coaching(_candidate(), None, "intermediate", "balanced", 5)


def test_gemini_live_confidence_proxy_allows_coaching_candidate():
    assert should_deliver_coaching(
        _candidate(),
        GEMINI_LIVE_STT_CONFIDENCE_PROXY,
        "intermediate",
        "balanced",
        5,
    )


def test_uncertainty_gate_suppresses_low_coaching_confidence():
    assert not should_deliver_coaching(_candidate(confidence=0.74), 0.90, "intermediate", "balanced", 5)


def test_level_gate_suppresses_naturalness_for_beginners():
    assert not should_deliver_coaching(
        _candidate(area="naturalness", guidance_type="naturalness_suggestion"),
        0.95,
        "beginner",
        "detailed",
        5,
    )


def test_preference_frequency_gates():
    assert not should_deliver_coaching(_candidate(), 0.95, "intermediate", "minimal", 2)
    assert should_deliver_coaching(_candidate(), 0.95, "intermediate", "minimal", 3)
    assert not should_deliver_coaching(_candidate(), 0.95, "intermediate", "balanced", 1)
    assert should_deliver_coaching(_candidate(), 0.95, "intermediate", "balanced", 2)
    assert should_deliver_coaching(_candidate(), 0.95, "intermediate", "detailed", 1)
