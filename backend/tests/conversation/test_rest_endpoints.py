import base64
from uuid import uuid4

import jwt
from fastapi.testclient import TestClient

from app.config import settings
from app.database import Base, engine
from app.main import app


def _auth_headers(learner_id: str | None = None) -> dict[str, str]:
    sub = learner_id or str(uuid4())
    token = jwt.encode({"sub": sub}, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    return {"Authorization": f"Bearer {token}"}

print(_auth_headers())  # This will print the generated auth headers for debugging purposes

def setup_module():
    settings.voice_provider_mode = "mock"
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)


def test_requires_auth():
    with TestClient(app) as client:
        res = client.get("/api/sessions")
        assert res.status_code == 401


def test_sessions_lifecycle_and_turns_history():
    headers = _auth_headers()
    with TestClient(app) as client:
        create_res = client.post(
            "/api/sessions",
            headers=headers,
        )
        assert create_res.status_code == 201
        body = create_res.json()
        session_id = body["id"]
        assert body["status"] == "active"
        assert body["greetingText"]
        assert body["greetingAudioBase64"]
        assert base64.b64decode(body["greetingAudioBase64"]).startswith(b"RIFF")

        sessions_res = client.get("/api/sessions", headers=headers)
        assert sessions_res.status_code == 200
        assert any(s["id"] == session_id for s in sessions_res.json())

        turns_res = client.get(f"/api/sessions/{session_id}/turns", headers=headers)
        assert turns_res.status_code == 200
        assert len(turns_res.json()) == 1
        assert turns_res.json()[0]["role"] == "ai"

        end_res = client.post(f"/api/sessions/{session_id}/end", headers=headers)
        assert end_res.status_code == 200
        recap = end_res.json()
        assert recap["sessionId"] == session_id
        assert len(recap["selectedImprovementSummaries"]) >= 1
        assert recap["positiveObservation"]

        get_recap_res = client.get(f"/api/sessions/{session_id}/recap", headers=headers)
        assert get_recap_res.status_code == 200
        assert get_recap_res.json()["id"] == recap["id"]


def test_starting_new_session_completes_previous_session_for_same_learner():
    learner_id = str(uuid4())
    headers = _auth_headers(learner_id)
    other_learner_headers = _auth_headers()

    with TestClient(app) as client:
        first_session_res = client.post("/api/sessions", headers=headers)
        assert first_session_res.status_code == 201
        first_session_id = first_session_res.json()["id"]

        other_session_res = client.post(
            "/api/sessions",
            headers=other_learner_headers,
        )
        assert other_session_res.status_code == 201
        other_session_id = other_session_res.json()["id"]

        second_session_res = client.post("/api/sessions", headers=headers)
        assert second_session_res.status_code == 201
        second_session_id = second_session_res.json()["id"]

        sessions = client.get("/api/sessions", headers=headers).json()
        first_session = next(
            session for session in sessions if session["id"] == first_session_id
        )
        second_session = next(
            session for session in sessions if session["id"] == second_session_id
        )
        assert first_session["status"] == "completed"
        assert first_session["endedAt"] is not None
        assert second_session["status"] == "active"

        recap_res = client.get(
            f"/api/sessions/{first_session_id}/recap",
            headers=headers,
        )
        assert recap_res.status_code == 200

        other_sessions = client.get(
            "/api/sessions",
            headers=other_learner_headers,
        ).json()
        other_session = next(
            session for session in other_sessions if session["id"] == other_session_id
        )
        assert other_session["status"] == "active"
