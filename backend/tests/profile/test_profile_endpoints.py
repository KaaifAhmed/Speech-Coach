import base64

from fastapi.testclient import TestClient

from app.config import settings
from app.database import Base, engine
from app.main import app


def setup_module():
    settings.voice_provider_mode = "mock"
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)


def test_register_profile_dashboard_and_feedback_flag():
    with TestClient(app) as client:
        reg = client.post(
            "/api/learners",
            json={
                "name": "Amina",
                "nativeLanguage": "Urdu",
                "proficiencyLevel": "intermediate",
                "interests": ["cooking", "travel"],
                "feedbackPreference": "balanced",
            },
        )
        assert reg.status_code == 201
        token = reg.json()["token"]
        headers = {"Authorization": f"Bearer {token}"}

        prof = client.get("/api/profile", headers=headers)
        assert prof.status_code == 200
        assert prof.json()["name"] == "Amina"
        assert prof.json()["targetLanguage"] == "en"
        assert prof.json()["selectedAvatarId"] == "avatar_1"

        patched = client.patch(
            "/api/profile",
            json={"feedbackPreference": "detailed", "interests": ["music"], "selectedAvatarId": "avatar_3"},
            headers=headers,
        )
        assert patched.status_code == 200
        assert patched.json()["feedbackPreference"] == "detailed"
        assert patched.json()["interests"] == ["music"]
        assert patched.json()["selectedAvatarId"] == "avatar_3"

        # Run a conversation session + turn + end to verify update_progress & dashboard
        sess = client.post("/api/sessions", json={"topicOrScenario": "Music"}, headers=headers)
        assert sess.status_code == 201
        session_id = sess.json()["id"]

        with client.websocket_connect(f"/ws/sessions/{session_id}", headers=headers) as ws:
            ws.send_json({"type": "audio_chunk", "data": base64.b64encode(b"audio").decode("ascii")})
            ws.send_json({"type": "turn_end"})
            _ = ws.receive_json()  # user_transcript
            _ = ws.receive_json()  # ai_response
            moment_msg = ws.receive_json()
            moment_id = moment_msg["moment"]["id"]

        end_res = client.post(f"/api/sessions/{session_id}/end", headers=headers)
        assert end_res.status_code == 200

        recap_flag = client.post(
            "/api/feedback-flags",
            json={"targetType": "recap", "targetId": session_id},
            headers=headers,
        )
        assert recap_flag.status_code == 200
        assert recap_flag.json()["status"] == "recorded"

        dash = client.get("/api/dashboard", headers=headers)
        assert dash.status_code == 200
        assert dash.json()["progress"]["activityMeasures"]["totalSessions"] == 1

        flag = client.post(
            "/api/feedback-flags",
            json={"targetType": "coaching_moment", "targetId": moment_id, "reason": "Too strict"},
            headers=headers,
        )
        assert flag.status_code == 200
        assert flag.json()["status"] == "recorded"
