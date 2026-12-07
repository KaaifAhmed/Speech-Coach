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
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)


def test_requires_auth():
    with TestClient(app) as client:
        res = client.get("/api/topics")
        assert res.status_code == 401


def test_topics_and_session_lifecycle():
    headers = _auth_headers()
    with TestClient(app) as client:
        topics_res = client.get("/api/topics", headers=headers)
        assert topics_res.status_code == 200
        assert "Open conversation" in topics_res.json()["topics"]

        create_res = client.post(
            "/api/sessions",
            json={"topicOrScenario": "Ordering coffee"},
            headers=headers,
        )
        assert create_res.status_code == 201
        session_id = create_res.json()["id"]
        assert create_res.json()["status"] == "active"

        end_res = client.post(f"/api/sessions/{session_id}/end", headers=headers)
        assert end_res.status_code == 200
        recap = end_res.json()
        assert recap["sessionId"] == session_id
        assert len(recap["selectedImprovementSummaries"]) >= 1
        assert recap["positiveObservation"]

        get_recap_res = client.get(f"/api/sessions/{session_id}/recap", headers=headers)
        assert get_recap_res.status_code == 200
        assert get_recap_res.json()["id"] == recap["id"]
