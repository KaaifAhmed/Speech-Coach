import asyncio
import base64
from types import SimpleNamespace
from uuid import UUID, uuid4

import jwt
from fastapi.testclient import TestClient

from app.config import settings
from app.conversation import service as conversation_service
from app.conversation.provider import (
    CloudVoiceProvider,
    GeminiLiveConnectionClosedError,
    LiveTurnUpdate,
    ReplyAndCoachingResult,
)
from app.conversation import router as conversation_router
from app.conversation.router import _open_live_for_buffered_audio
from app.conversation.session_manager import ephemeral_session_manager
from app.database import Base, engine
from app.main import app
from app.profile.service import LearnerContext


def setup_module():
    settings.voice_provider_mode = "mock"
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)


def test_reopening_live_replays_all_buffered_audio(monkeypatch):
    history = []
    audio = bytes(range(256)) * 70
    replayed_chunks = []
    learner_context = LearnerContext(
        learner_id=UUID(int=1),
        name="Sam",
        proficiency_level="intermediate",
        interests=["music"],
        feedback_preference="balanced",
    )

    class _LiveConversation:
        async def send_audio_chunk(self, chunk):
            replayed_chunks.append(chunk)

        async def close(self):
            pass

    class _Provider(CloudVoiceProvider):
        async def open_live_conversation(self, learner_context, in_memory_history):
            assert in_memory_history is history
            return _LiveConversation()

    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    conversation = asyncio.run(
        _open_live_for_buffered_audio(
            _Provider(),
            learner_context=learner_context,
            history=history,
            audio_bytes=audio,
        )
    )

    assert conversation is not None
    assert b"".join(replayed_chunks) == audio
    assert [len(chunk) for chunk in replayed_chunks] == [8192, 8192, 1536]


def test_websocket_recovers_closed_live_connection_and_replays_turn(monkeypatch):
    class _ExpiredLiveConversation:
        is_closed = False

        async def send_audio_chunk(self, chunk):
            raise GeminiLiveConnectionClosedError(
                "Gemini Live connection is closed."
            )

        async def close(self):
            pass

    class _RecoveredLiveConversation:
        is_closed = False

        def __init__(self):
            self.received_audio = bytearray()

        async def send_audio_chunk(self, chunk):
            self.received_audio.extend(chunk)

        async def finish_audio_turn(self):
            yield LiveTurnUpdate(
                input_transcription="hello",
                output_transcription="Hi there!",
                turn_complete=True,
            )

        async def close(self):
            pass

    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    provider = CloudVoiceProvider()
    recovered_conversation = _RecoveredLiveConversation()
    open_calls = 0

    async def open_live_conversation(learner_context, history):
        nonlocal open_calls
        open_calls += 1
        if open_calls == 1:
            return _ExpiredLiveConversation()
        return recovered_conversation

    async def generate_reply_and_coaching(**kwargs):
        return ReplyAndCoachingResult(reply_text="unused")

    monkeypatch.setattr(provider, "open_live_conversation", open_live_conversation)
    monkeypatch.setattr(
        provider,
        "generate_reply_and_coaching",
        generate_reply_and_coaching,
    )
    monkeypatch.setattr(conversation_router, "get_voice_provider", lambda: provider)

    learner_id = str(uuid4())
    token = jwt.encode(
        {"sub": learner_id},
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )
    headers = {"Authorization": f"Bearer {token}"}
    audio = b"\x01\x00" * 8

    with TestClient(app) as client:
        response = client.post(
            "/api/sessions",
            json={"topicOrScenario": "Travel"},
            headers=headers,
        )
        assert response.status_code == 201
        session_id = response.json()["id"]

        with client.websocket_connect(
            f"/ws/sessions/{session_id}",
            headers=headers,
        ) as websocket:
            websocket.send_json(
                {
                    "type": "audio_chunk",
                    "data": base64.b64encode(audio).decode("ascii"),
                }
            )
            websocket.send_json({"type": "turn_end"})

            assert websocket.receive_json()["type"] == "user_transcript"
            ai_response = websocket.receive_json()
            assert ai_response["type"] == "ai_response"
            assert ai_response["text"] == "Hi there!"

    assert open_calls == 2
    assert bytes(recovered_conversation.received_audio) == audio


def test_websocket_reopens_live_connection_for_each_turn(monkeypatch):
    opened_histories = []
    closed_connections = []

    class _LiveConversation:
        def __init__(self, turn_number):
            self.turn_number = turn_number

        async def send_audio_chunk(self, chunk):
            pass

        async def generate_text_response(self, text):
            return SimpleNamespace(
                output_text="Welcome, Sam!",
                audio_data=b"\x00\x00" * 8,
            )

        async def finish_audio_turn(self):
            yield LiveTurnUpdate(
                input_transcription=f"hello {self.turn_number}",
                output_transcription=f"response {self.turn_number}",
                turn_complete=True,
            )

        async def close(self):
            closed_connections.append(self.turn_number)

    monkeypatch.setattr(
        "app.conversation.provider.init_chat_model",
        lambda **kwargs: object(),
    )
    provider = CloudVoiceProvider()

    async def open_live_conversation(learner_context, history):
        turn_number = len(opened_histories)
        opened_histories.append(list(history))
        return _LiveConversation(turn_number)

    async def generate_reply_and_coaching(**kwargs):
        return ReplyAndCoachingResult(reply_text="unused")

    monkeypatch.setattr(provider, "open_live_conversation", open_live_conversation)
    monkeypatch.setattr(
        provider,
        "generate_reply_and_coaching",
        generate_reply_and_coaching,
    )
    monkeypatch.setattr(conversation_service, "get_voice_provider", lambda: provider)
    monkeypatch.setattr(conversation_router, "get_voice_provider", lambda: provider)

    learner_id = str(uuid4())
    token = jwt.encode(
        {"sub": learner_id},
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )
    headers = {"Authorization": f"Bearer {token}"}
    audio = base64.b64encode(b"\x01\x00" * 8).decode("ascii")

    with TestClient(app) as client:
        response = client.post(
            "/api/sessions",
            json={"topicOrScenario": "Travel"},
            headers=headers,
        )
        assert response.status_code == 201
        session_id = response.json()["id"]
        assert opened_histories == [[]]
        assert closed_connections == [0]

        with client.websocket_connect(
            f"/ws/sessions/{session_id}",
            headers=headers,
        ) as websocket:
            for turn_number in (1, 2):
                websocket.send_json({"type": "audio_chunk", "data": audio})
                websocket.send_json({"type": "turn_end"})

                transcript = websocket.receive_json()
                assert transcript == {
                    "type": "user_transcript",
                    "text": f"hello {turn_number}",
                }
                ai_response = websocket.receive_json()
                assert ai_response == {
                    "type": "ai_response",
                    "text": f"response {turn_number}",
                    "audioStreamComplete": True,
                }

    assert closed_connections == [0, 1, 2]
    assert len(opened_histories) == 3
    assert [turn.text for turn in opened_histories[1]] == ["Welcome, Sam!"]
    assert [turn.text for turn in opened_histories[2][-2:]] == [
        "hello 1",
        "response 1",
    ]


def test_websocket_turn_and_ephemeral_cleanup():
    learner_id = str(uuid4())
    token = jwt.encode({"sub": learner_id}, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    headers = {"Authorization": f"Bearer {token}"}

    with TestClient(app) as client:
        res = client.post(
            "/api/sessions",
            json={"topicOrScenario": "Travel"},
            headers=headers,
        )
        assert res.status_code == 201
        session_id = res.json()["id"]

        with client.websocket_connect(f"/ws/sessions/{session_id}", headers=headers) as ws:
            ws.send_json(
                {
                    "type": "resync_context",
                    "recentTurns": [{"role": "ai", "text": "Where would you like to travel?"}],
                }
            )
            ws.send_json(
                {
                    "type": "audio_chunk",
                    "data": base64.b64encode(b"fake-pcm-audio").decode("ascii"),
                }
            )
            ws.send_json({"type": "turn_end"})

            transcript_msg = ws.receive_json()
            assert transcript_msg["type"] == "user_transcript"
            assert transcript_msg["text"]

            first_msg = ws.receive_json()
            assert first_msg["type"] == "ai_response"
            assert "text" in first_msg and "audioBase64" in first_msg
            assert base64.b64decode(first_msg["audioBase64"]).startswith(b"RIFF")

            second_msg = ws.receive_json()
            assert second_msg["type"] == "coaching_moment"
            assert second_msg["moment"]["guidanceType"] == "correction"

        turns_res = client.get(f"/api/sessions/{session_id}/turns", headers=headers)
        assert turns_res.status_code == 200
        roles = [t["role"] for t in turns_res.json()]
        assert roles == ["ai", "learner", "ai"]

        end_res = client.post(f"/api/sessions/{session_id}/end", headers=headers)
        assert end_res.status_code == 200
        assert UUID(session_id) not in ephemeral_session_manager._sessions


def test_websocket_nudge_returns_spoken_nudge_and_persists_it():
    learner_id = str(uuid4())
    token = jwt.encode({"sub": learner_id}, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    headers = {"Authorization": f"Bearer {token}"}

    with TestClient(app) as client:
        response = client.post(
            "/api/sessions",
            json={"topicOrScenario": "Open conversation"},
            headers=headers,
        )
        assert response.status_code == 201, response.text
        session_id = response.json()["id"]

        with client.websocket_connect(
            f"/ws/sessions/{session_id}",
            headers=headers,
        ) as websocket:
            websocket.send_json(
                {"type": "nudge_user", "text": "nudge the user"}
            )
            nudge = websocket.receive_json()

        assert nudge["type"] == "ai_response"
        assert nudge["isNudge"] is True
        assert nudge["text"] == (
            "Whenever you're ready, I'd love to hear what you think."
        )
        assert base64.b64decode(nudge["audioBase64"]).startswith(b"RIFF")

        turns = client.get(
            f"/api/sessions/{session_id}/turns",
            headers=headers,
        )
        assert turns.status_code == 200
        assert turns.json()[-1]["text"] == nudge["text"]
