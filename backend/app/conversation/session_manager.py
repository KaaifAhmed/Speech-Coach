from dataclasses import dataclass, field
from uuid import UUID

from app.conversation.provider import GeminiLiveConversation
from app.conversation.schemas import Turn


@dataclass
class EphemeralSessionState:
    """In-memory only state for an active session; never persisted to DB (NFR-07)."""

    audio_buffer: bytearray = field(default_factory=bytearray)
    history: list[Turn] = field(default_factory=list)
    turns_since_last_coaching: int = 99  # allow coaching on first eligible turn
    live_conversation: GeminiLiveConversation | None = None


class EphemeralSessionManager:
    """Manages in-memory audio buffers and conversation transcripts for active sessions."""

    def __init__(self) -> None:
        self._sessions: dict[UUID, EphemeralSessionState] = {}

    def get_or_create(self, session_id: UUID) -> EphemeralSessionState:
        if session_id not in self._sessions:
            self._sessions[session_id] = EphemeralSessionState()
        return self._sessions[session_id]

    def append_audio_chunk(self, session_id: UUID, chunk: bytes) -> None:
        state = self.get_or_create(session_id)
        state.audio_buffer.extend(chunk)

    def pop_audio_buffer(self, session_id: UUID) -> bytes:
        state = self.get_or_create(session_id)
        data = bytes(state.audio_buffer)
        state.audio_buffer.clear()
        return data

    def append_turn(self, session_id: UUID, role: str, text: str) -> None:
        state = self.get_or_create(session_id)
        state.history.append(Turn(role=role, text=text))  # type: ignore[arg-type]

    def resync_context(self, session_id: UUID, recent_turns: list[Turn]) -> None:
        state = self.get_or_create(session_id)
        state.history = list(recent_turns)

    def set_live_conversation(
        self,
        session_id: UUID,
        conversation: GeminiLiveConversation,
    ) -> None:
        self.get_or_create(session_id).live_conversation = conversation

    def take_live_conversation(
        self,
        session_id: UUID,
    ) -> GeminiLiveConversation | None:
        state = self.get_or_create(session_id)
        conversation = state.live_conversation
        state.live_conversation = None
        return conversation

    def discard_session(self, session_id: UUID) -> None:
        self._sessions.pop(session_id, None)


ephemeral_session_manager = EphemeralSessionManager()
