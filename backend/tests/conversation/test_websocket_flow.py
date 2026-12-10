import base64
from uuid import UUID, uuid4

import jwt
from fastapi.testclient import TestClient

from app.config import settings
from app.conversation.session_manager import ephemeral_session_manager
from app.database import Base, engine
from app.main import app


def setup_module():
    settings.voice_provider_mode = "mock"
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)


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
