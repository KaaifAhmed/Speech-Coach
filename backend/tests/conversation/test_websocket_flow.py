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

            first_msg = ws.receive_json()
            assert first_msg["type"] == "ai_response"
            assert "text" in first_msg and "audioBase64" in first_msg

            second_msg = ws.receive_json()
            assert second_msg["type"] == "coaching_moment"
            assert second_msg["moment"]["guidanceType"] == "correction"

        end_res = client.post(f"/api/sessions/{session_id}/end", headers=headers)
        assert end_res.status_code == 200
        assert UUID(session_id) not in ephemeral_session_manager._sessions
