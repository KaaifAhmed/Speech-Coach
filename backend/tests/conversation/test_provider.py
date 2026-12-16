import asyncio
import io
import wave
from collections.abc import AsyncIterator
from types import SimpleNamespace
from uuid import UUID

from app.config import settings
from app.conversation.provider import (
    GEMINI_LIVE_STT_CONFIDENCE_PROXY,
    CandidateCoaching,
    CloudVoiceProvider,
    GeminiLiveConnectionClosedError,
    LiveTurnUpdate,
    MockVoiceProvider,
    ReplyAndCoachingResult,
)
from app.conversation.schemas import Turn
from app.profile.service import LearnerContext


def _learner_context() -> LearnerContext:
    return LearnerContext(
        learner_id=UUID("00000000-0000-0000-0000-000000000001"),
        name="Sam",
        proficiency_level="intermediate",
        interests=["music"],
        feedback_preference="balanced",
    )


class _LiveSession:
    def __init__(self, response):
        self.response = response
        self.sent = []

    async def __aenter__(self):
        return self

    async def __aexit__(self, exc_type, exc_value, traceback):
        return False

    async def send_realtime_input(self, **kwargs):
        self.sent.append(kwargs)

    async def receive(self):
        yield self.response


def _server_response(
    *,
    input_text=None,
    output_text="Hello there!",
    audio_data=b"\x00\x00" * 8,
):
    return SimpleNamespace(
        server_content=SimpleNamespace(
            input_transcription=(
                SimpleNamespace(text=input_text) if input_text is not None else None
            ),
            output_transcription=(
                SimpleNamespace(text=output_text) if output_text is not None else None
            ),
            model_turn=SimpleNamespace(
                parts=[
                    SimpleNamespace(
                        inline_data=(
                            SimpleNamespace(data=audio_data) if audio_data else None
                        )
                    )
                ]
            ),
            turn_complete=True,
        )
    )


def _create_provider(monkeypatch, response) -> tuple[CloudVoiceProvider, _LiveSession, dict]:
    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    live_session = _LiveSession(response)
    capture = {}

    class _Live:
        def connect(self, *, model, config):
            capture["model"] = model
            capture["config"] = config
            return live_session

    async def close_client():
        capture["client_closed"] = True

    monkeypatch.setattr(
        "app.conversation.provider.genai.Client",
        lambda **kwargs: SimpleNamespace(
            aio=SimpleNamespace(live=_Live(), aclose=close_client)
        ),
    )
    return CloudVoiceProvider(), live_session, capture


def test_cloud_greeting_uses_live_audio_and_transcription(monkeypatch):
    provider, live_session, capture = _create_provider(
        monkeypatch, _server_response(output_text="Hi Sam, what music do you enjoy?")
    )

    greeting, audio = asyncio.run(provider.generate_greeting_audio(_learner_context()))

    assert greeting == "Hi Sam, what music do you enjoy?"
    with wave.open(io.BytesIO(audio), "rb") as wav:
        assert wav.getframerate() == 24000
        assert wav.getnframes() == 8
    assert capture["model"] == settings.gemini_live_model
    assert capture["config"].response_modalities == ["AUDIO"]
    assert capture["config"].output_audio_transcription is not None
    assert live_session.sent[0]["text"].startswith("Greet Sam")
    assert capture["client_closed"]


def test_cloud_audio_turn_uses_live_transcript_and_pcm_audio(monkeypatch):
    provider, live_session, capture = _create_provider(
        monkeypatch,
        _server_response(
            input_text="I like music.",
            output_text="That sounds great!",
        ),
    )
    coaching_calls = []

    async def generate_coaching(**kwargs):
        coaching_calls.append(kwargs)
        return ReplyAndCoachingResult(
            reply_text="unused generated reply",
            candidate_coaching=CandidateCoaching(
                feedback_area="vocabulary",
                guidance_type="naturalness_suggestion",
                guidance_summary="Try 'enjoy' instead of 'like' here.",
                confidence=0.9,
            ),
        )

    provider.generate_reply_and_coaching = generate_coaching

    result = asyncio.run(
        provider.respond_to_audio(
            audio_bytes=b"\x01\x00" * 8,
            in_memory_history=[],
            learner_context=_learner_context(),
        )
    )

    assert result.transcription.text == "I like music."
    assert result.transcription.confidence == GEMINI_LIVE_STT_CONFIDENCE_PROXY
    assert result.response.reply_text == "That sounds great!"
    assert result.response.candidate_coaching is not None
    assert result.response.candidate_coaching.feedback_area == "vocabulary"
    assert coaching_calls[0]["stt_confidence"] == GEMINI_LIVE_STT_CONFIDENCE_PROXY
    with wave.open(io.BytesIO(result.audio_bytes), "rb") as wav:
        assert wav.getframerate() == 24000
        assert wav.getnframes() == 8
    assert capture["model"] == settings.gemini_live_model
    assert capture["config"].input_audio_transcription is not None
    assert capture["config"].output_audio_transcription is not None
    assert live_session.sent[0]["audio"].mime_type == "audio/pcm;rate=16000"
    assert live_session.sent[1] == {"audio_stream_end": True}
    assert capture["client_closed"]


def test_persistent_live_conversation_streams_input_and_output(monkeypatch):
    class _StreamingSession:
        def __init__(self):
            self.sent = []
            self.responses: asyncio.Queue[object] = asyncio.Queue()
            self.closed = False

        async def send_client_content(self, **kwargs):
            self.sent.append({"context": kwargs})

        async def send_realtime_input(self, **kwargs):
            self.sent.append(kwargs)
            if kwargs.get("text"):
                await self.responses.put(
                    _server_response(
                        output_text="Welcome, Sam!",
                        audio_data=b"\x00\x00" * 2,
                    )
                )
            elif kwargs.get("audio_stream_end"):
                await self.responses.put(
                    _server_response(
                        input_text="hello there",
                        output_text="Nice to hear from you.",
                        audio_data=b"\x00\x00" * 4,
                    )
                )

        async def receive(self) -> AsyncIterator[object]:
            while True:
                yield await self.responses.get()

    class _ContextManager:
        def __init__(self, session):
            self.session = session

        async def __aenter__(self):
            return self.session

        async def __aexit__(self, exc_type, exc_value, traceback):
            self.session.closed = True
            return False

    live_session = _StreamingSession()
    capture = {}

    class _Live:
        def connect(self, *, model, config):
            capture["model"] = model
            capture["config"] = config
            return _ContextManager(live_session)

    async def close_client():
        capture["client_closed"] = True

    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    monkeypatch.setattr(
        "app.conversation.provider.genai.Client",
        lambda **kwargs: SimpleNamespace(
            aio=SimpleNamespace(live=_Live(), aclose=close_client)
        ),
    )
    provider = CloudVoiceProvider()

    async def run_turn():
        conversation = await provider.open_live_conversation(
            _learner_context(),
            [
                SimpleNamespace(role="ai", text="Welcome back!"),
            ],
        )
        greeting = await conversation.generate_text_response("Greet Sam.")
        assert greeting.output_text == "Welcome, Sam!"
        assert greeting.audio_data == b"\x00\x00" * 2
        await conversation.send_audio_chunk(b"\x01\x00" * 4)
        assert live_session.sent[2]["audio"].mime_type == "audio/pcm;rate=16000"
        updates = [update async for update in conversation.finish_audio_turn()]
        await conversation.close()
        return updates

    updates = asyncio.run(run_turn())

    assert capture["model"] == settings.gemini_live_model
    assert live_session.sent[0]["context"]["turns"][0].role == "model"
    assert live_session.sent[0]["context"]["turn_complete"] is False
    assert live_session.sent[1] == {"text": "Greet Sam."}
    assert live_session.sent[-1] == {"audio_stream_end": True}
    assert len(updates) == 1
    assert updates[0] == LiveTurnUpdate(
        input_transcription="hello there",
        output_transcription="Nice to hear from you.",
        audio_chunk=b"\x00\x00" * 4,
        turn_complete=True,
    )
    assert live_session.closed
    assert capture["client_closed"]


def test_persistent_live_conversation_reports_clean_disconnect(monkeypatch):
    class _ClosedSession:
        async def send_realtime_input(self, **kwargs):
            pass

        async def receive(self) -> AsyncIterator[object]:
            if False:
                yield None

    class _ContextManager:
        async def __aenter__(self):
            return _ClosedSession()

        async def __aexit__(self, exc_type, exc_value, traceback):
            return False

    capture = {}

    class _Live:
        def connect(self, *, model, config):
            return _ContextManager()

    async def close_client():
        capture["client_closed"] = True

    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    monkeypatch.setattr(
        "app.conversation.provider.genai.Client",
        lambda **kwargs: SimpleNamespace(
            aio=SimpleNamespace(live=_Live(), aclose=close_client)
        ),
    )
    provider = CloudVoiceProvider()

    async def run_turn():
        conversation = await provider.open_live_conversation(_learner_context(), [])
        await asyncio.sleep(0)
        assert conversation.is_closed
        try:
            async for _ in conversation.finish_audio_turn():
                pass
        except GeminiLiveConnectionClosedError:
            pass
        else:
            raise AssertionError("Expected a disconnect before turn completion")
        await conversation.close()

    asyncio.run(run_turn())
    assert capture["client_closed"]


def test_cloud_nudge_asks_llm_for_gentle_follow_up_and_synthesizes_it(monkeypatch):
    provider, _, _ = _create_provider(monkeypatch, _server_response())
    captured = {}

    class _NudgeLlm:
        def with_structured_output(self, output_type):
            assert output_type.__name__ == "_NudgeOutput"
            return self

        async def ainvoke(self, messages):
            captured["messages"] = messages
            return SimpleNamespace(message="Would you like to tell me more?")

    async def synthesize_speech(text, avatar_id):
        captured["speech"] = (text, avatar_id)
        return b"spoken nudge"

    provider._llm = _NudgeLlm()
    monkeypatch.setattr(provider, "synthesize_speech", synthesize_speech)
    history = [Turn(role="ai", text="What kind of music do you enjoy?")]

    text, audio = asyncio.run(provider.nudge_user(history, _learner_context()))

    assert text == "Would you like to tell me more?"
    assert audio == b"spoken nudge"
    assert "What kind of music do you enjoy?" in captured["messages"][1].content
    assert "without mentioning" in captured["messages"][0].content
    assert captured["speech"] == (text, _learner_context().selected_avatar_id)


def test_mock_nudge_returns_gentle_text_and_synthesized_audio():
    text, audio = asyncio.run(
        MockVoiceProvider().nudge_user([], _learner_context())
    )

    assert text == "Whenever you're ready, I'd love to hear what you think."
    with wave.open(io.BytesIO(audio), "rb") as wav:
        assert wav.getframerate() == 24000
        assert wav.getnframes() > 0


def test_mock_speech_synthesis_returns_wav_audio():
    audio_bytes = asyncio.run(MockVoiceProvider().synthesize_speech("Hello!"))

    with wave.open(io.BytesIO(audio_bytes), "rb") as wav:
        assert wav.getnchannels() == 1
        assert wav.getsampwidth() == 2
        assert wav.getframerate() == 24000
        assert wav.getnframes() > 0
