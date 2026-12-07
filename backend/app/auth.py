from uuid import UUID

import jwt
from fastapi import Depends, HTTPException, Query, WebSocket, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.config import settings

bearer_scheme = HTTPBearer(auto_error=False)


def create_access_token(learner_id: UUID) -> str:
    """Create a signed JWT for the given learnerId."""
    return jwt.encode({"sub": str(learner_id)}, settings.jwt_secret, algorithm=settings.jwt_algorithm)


def decode_learner_id(token: str) -> UUID:
    """Decode and validate a JWT, returning the learnerId UUID."""
    try:
        payload = jwt.decode(token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
        sub = payload.get("sub") or payload.get("learnerId")
        if not sub:
            raise ValueError("Missing learnerId/sub claim")
        return UUID(str(sub))
    except (jwt.PyJWTError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired authentication token",
        ) from exc


def get_current_learner_id(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> UUID:
    """FastAPI dependency that extracts learnerId from Authorization: Bearer <JWT>."""
    if not credentials or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing Authorization Bearer token",
        )
    return decode_learner_id(credentials.credentials)


def get_ws_learner_id(websocket: WebSocket) -> UUID:
    """Extract learnerId from WebSocket Authorization header or ?token= query param."""
    auth_header = websocket.headers.get("authorization", "")
    raw_token = websocket.query_params.get("token")
    if auth_header.lower().startswith("bearer "):
        raw_token = auth_header[7:].strip()
    if not raw_token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing WebSocket authentication token",
        )
    return decode_learner_id(raw_token)
