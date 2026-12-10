import base64
import asyncio
import io
import wave
from types import SimpleNamespace
from uuid import UUID

from langchain_core.messages import AIMessage, HumanMessage, SystemMessage

from app.config import settings
from app.conversation.provider import CloudVoiceProvider, MockVoiceProvider
from app.profile.service import LearnerContext


class _GreetingLLM:
    def __init__(self, content: str | list[dict[str, object]] = "Hello there!") -> None:
        self.messages: list[SystemMessage | HumanMessage] = []
        self.content = content

    async def ainvoke(self, messages: list[SystemMessage | HumanMessage]) -> AIMessage:
        self.messages = messages
        return AIMessage(content=self.content)


def _create_provider(monkeypatch, llm: _GreetingLLM) -> CloudVoiceProvider:
    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: llm,
    )
    return CloudVoiceProvider()


def _learner_context() -> LearnerContext:
    return LearnerContext(
        learner_id=UUID("00000000-0000-0000-0000-000000000001"),
        name="Sam",
        proficiency_level="intermediate",
        interests=["music"],
        feedback_preference="balanced",
    )


def test_cloud_greeting_includes_user_content(monkeypatch):
    llm = _GreetingLLM()
    provider = _create_provider(monkeypatch, llm)

    greeting = asyncio.run(provider.generate_greeting(_learner_context()))

    assert greeting == "Hello there!"
    assert any(isinstance(message, SystemMessage) for message in llm.messages)
    assert any(isinstance(message, HumanMessage) for message in llm.messages)


def test_cloud_greeting_extracts_text_from_content_blocks(monkeypatch):
    llm = _GreetingLLM(
        content=[
            {
                "type": "text",
                "text": "Hi Sam! What do you enjoy talking about?",
                "extras": {"signature": "provider metadata"},
            },
        ]
    )
    provider = _create_provider(monkeypatch, llm)

    greeting = asyncio.run(provider.generate_greeting(_learner_context()))

    assert greeting == "Hi Sam! What do you enjoy talking about?"


def test_cloud_speech_synthesis_returns_decoded_tts_audio(monkeypatch):
    audio_responses = [
        b"RIFF\x00\x00\x00\x00WAVE one",
        b"RIFF\x00\x00\x00\x00WAVE two",
    ]

    class _Interactions:
        requests = []

        async def create(self, **kwargs):
            self.requests.append(kwargs)
            return SimpleNamespace(
                output_audio=SimpleNamespace(
                    data=base64.b64encode(audio_responses[len(self.requests) - 1]).decode("ascii"),
                )
            )

    class _AsyncClient:
        def __init__(self):
            self.interactions = _Interactions()
            self.closed = False

        async def aclose(self):
            self.closed = True

    async_client = _AsyncClient()
    monkeypatch.setattr(
        "app.conversation.provider.genai.Client",
        lambda **kwargs: SimpleNamespace(aio=async_client),
    )
    provider = _create_provider(monkeypatch, _GreetingLLM())

    async def synthesize_two_replies():
        return [
            await provider.synthesize_speech("Hello!"),
            await provider.synthesize_speech("How are you?"),
        ]

    results = asyncio.run(synthesize_two_replies())

    assert results == audio_responses
    assert [
        request["input"][0]["content"][0]["text"]
        for request in async_client.interactions.requests
    ] == ["Hello!", "How are you?"]
    assert all(
        request["response_format"] == {"type": "audio"}
        and request["model"] == settings.tts_model
        for request in async_client.interactions.requests
    )
    assert async_client.closed


def test_cloud_live_audio_turn_returns_transcripts_and_wav(monkeypatch):
    class _LiveSession:
        def __init__(self):
            self.sent = []

        async def __aenter__(self):
            return self

        async def __aexit__(self, exc_type, exc_value, traceback):
            return False

        async def send_realtime_input(self, **kwargs):
            self.sent.append(kwargs)

        async def receive(self):
            yield SimpleNamespace(
                server_content=SimpleNamespace(
                    input_transcription=SimpleNamespace(text="I like music."),
                    output_transcription=SimpleNamespace(text="That sounds great!"),
                    model_turn=SimpleNamespace(
                        parts=[
                            SimpleNamespace(
                                inline_data=SimpleNamespace(data=b"\x00\x00" * 8)
                            )
                        ]
                    ),
                    turn_complete=True,
                )
            )

    class _Live:
        def __init__(self, session):
            self.session = session
            self.model = None
            self.config = None

        def connect(self, *, model, config):
            self.model = model
            self.config = config
            return self.session

    class _AsyncClient:
        def __init__(self, live):
            self.live = live
            self.closed = False

        async def aclose(self):
            self.closed = True

    live_session = _LiveSession()
    live = _Live(live_session)
    async_client = _AsyncClient(live)
    monkeypatch.setattr(
        "app.conversation.provider.genai.Client",
        lambda **kwargs: SimpleNamespace(
            aio=SimpleNamespace(live=live, aclose=async_client.aclose)
        ),
    )
    provider = _create_provider(monkeypatch, _GreetingLLM())

    result = asyncio.run(
        provider.respond_to_audio(
            audio_bytes=b"\x01\x00" * 8,
            in_memory_history=[],
            learner_context=_learner_context(),
        )
    )

    assert result.transcription.text == "I like music."
    assert result.transcription.confidence is None
    assert result.response.reply_text == "That sounds great!"
    with wave.open(io.BytesIO(result.audio_bytes), "rb") as wav:
        assert wav.getframerate() == 24000
        assert wav.getnframes() == 8
    assert live.model == settings.gemini_live_model
    assert live.config.response_modalities == ["AUDIO"]
    assert live.config.input_audio_transcription is not None
    assert live.config.output_audio_transcription is not None
    assert live_session.sent[0]["audio"].mime_type == "audio/pcm;rate=16000"
    assert live_session.sent[1] == {"audio_stream_end": True}
    assert async_client.closed


def test_mock_speech_synthesis_returns_wav_audio():
    audio_bytes = asyncio.run(MockVoiceProvider().synthesize_speech("Hello!"))

    with wave.open(io.BytesIO(audio_bytes), "rb") as wav:
        assert wav.getnchannels() == 1
        assert wav.getsampwidth() == 2
        assert wav.getframerate() == 24000
        assert wav.getnframes() > 0
