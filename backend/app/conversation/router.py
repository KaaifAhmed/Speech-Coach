import base64
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, WebSocket, WebSocketDisconnect, status
from sqlalchemy.orm import Session

from app.auth import get_current_learner_id, get_ws_learner_id
from app.conversation import service
from app.conversation.coaching_filter import should_deliver_coaching
from app.conversation.models import CoachingMoment, ConversationTurn
from app.conversation.provider import get_voice_provider
from app.conversation.schemas import (
    CoachingMomentResponse,
    ConversationRecapResponse,
    ConversationSessionResponse,
    ConversationTurnResponse,
    StartSessionResponse,
    Turn,
)
from app.conversation.session_manager import ephemeral_session_manager
from app.database import get_db
from app.profile.service import get_learner_context

router = APIRouter(tags=["conversation"])


@router.get("/api/sessions", response_model=list[ConversationSessionResponse])
def list_sessions(
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> list[ConversationSessionResponse]:
    sessions = service.list_sessions(db, learner_id)
    return [ConversationSessionResponse.model_validate(s) for s in sessions]


@router.get("/api/sessions/{session_id}/turns", response_model=list[ConversationTurnResponse])
def list_session_turns(
    session_id: UUID,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> list[ConversationTurnResponse]:
    turns = service.list_session_turns(db, session_id, learner_id)
    return [ConversationTurnResponse.model_validate(t) for t in turns]


@router.post(
    "/api/sessions",
    response_model=StartSessionResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_session(
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> StartSessionResponse:
    session, greeting_text, greeting_audio_b64 = await service.start_session(
        db, learner_id
    )
    base = ConversationSessionResponse.model_validate(session)
    return StartSessionResponse(
        **base.model_dump(),
        greetingText=greeting_text,
        greetingAudioBase64=greeting_audio_b64,
    )


@router.post("/api/sessions/{session_id}/end", response_model=ConversationRecapResponse)
def end_session(
    session_id: UUID,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> ConversationRecapResponse:
    recap = service.end_session(db, session_id, learner_id)
    return ConversationRecapResponse.model_validate(recap)


@router.get("/api/sessions/{session_id}/recap", response_model=ConversationRecapResponse)
def get_recap(
    session_id: UUID,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> ConversationRecapResponse:
    recap = service.get_session_recap(db, session_id, learner_id)
    return ConversationRecapResponse.model_validate(recap)


@router.websocket("/ws/sessions/{session_id}")
async def conversation_websocket(
    websocket: WebSocket,
    session_id: UUID,
    db: Session = Depends(get_db),
) -> None:
    try:
        learner_id = get_ws_learner_id(websocket)
        session = service.get_owned_session(db, session_id, learner_id)
    except HTTPException:
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    if session.status != "active":
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    await websocket.accept()
    provider = get_voice_provider()
    learner_ctx = get_learner_context(db, learner_id)
    state = ephemeral_session_manager.get_or_create(session.id)

    try:
        while True:
            message = await websocket.receive_json()
            # await websocket.send_json({"type": "message", "content": message})  # Echo back for debugging
            msg_type = message.get("type")
            # print(f"Received message of type: {msg_type}, content: {message}")
            if msg_type == "audio_chunk":
                raw_b64 = message.get("data", "")
                try:
                    chunk = base64.b64decode(raw_b64)
                except Exception:
                    await websocket.send_json(
                        {
                            "type": "error",
                            "code": "INVALID_AUDIO_CHUNK",
                            "recoverable": True,
                            "message": "Audio chunk must be valid base64.",
                        }
                    )
                    continue
                ephemeral_session_manager.append_audio_chunk(session.id, chunk)

            elif msg_type == "resync_context":
                raw_turns = message.get("recentTurns", [])
                turns = [Turn.model_validate(t) for t in raw_turns]
                ephemeral_session_manager.resync_context(session.id, turns)

            elif msg_type == "turn_end":
                audio_bytes = ephemeral_session_manager.pop_audio_buffer(session.id)
                turn_result = await provider.respond_to_audio(
                    audio_bytes=audio_bytes,
                    in_memory_history=state.history,
                    learner_context=learner_ctx,
                )
                stt_result = turn_result.transcription
                if not stt_result.text:
                    await websocket.send_json(
                        {
                            "type": "error",
                            "code": "EMPTY_TRANSCRIPTION",
                            "recoverable": True,
                            "message": "Could not hear speech clearly. Please try again.",
                        }
                    )
                    continue

                await websocket.send_json({"type": "user_transcript", "text": stt_result.text})
                ephemeral_session_manager.append_turn(session.id, "learner", stt_result.text)
                db.add(ConversationTurn(session_id=session.id, role="learner", text=stt_result.text))

                ai_result = turn_result.response
                ephemeral_session_manager.append_turn(session.id, "ai", ai_result.reply_text)
                db.add(ConversationTurn(session_id=session.id, role="ai", text=ai_result.reply_text))
                db.commit()

                # Meaning-first: always send ai_response before coaching_moment (BR-01)
                await websocket.send_json(
                    {
                        "type": "ai_response",
                        "text": ai_result.reply_text,
                        "audioBase64": base64.b64encode(turn_result.audio_bytes).decode("ascii"),
                    }
                )

                state.turns_since_last_coaching += 1
                if should_deliver_coaching(
                    candidate=ai_result.candidate_coaching,
                    stt_confidence=stt_result.confidence,
                    proficiency_level=learner_ctx.proficiency_level,
                    feedback_preference=learner_ctx.feedback_preference,
                    turns_since_last_coaching=state.turns_since_last_coaching,
                ):
                    assert ai_result.candidate_coaching is not None
                    moment = CoachingMoment(
                        session_id=session.id,
                        feedback_area=ai_result.candidate_coaching.feedback_area,
                        guidance_type=ai_result.candidate_coaching.guidance_type,
                        guidance_summary=ai_result.candidate_coaching.guidance_summary,
                        learner_level_context=learner_ctx.proficiency_level,
                    )
                    db.add(moment)
                    db.commit()
                    db.refresh(moment)
                    state.turns_since_last_coaching = 0
                    await websocket.send_json(
                        {
                            "type": "coaching_moment",
                            "moment": CoachingMomentResponse.model_validate(moment).model_dump(
                                mode="json", by_alias=True
                            ),
                        }
                    )
            else:
                await websocket.send_json(
                    {
                        "type": "error",
                        "code": "UNKNOWN_MESSAGE_TYPE",
                        "recoverable": True,
                        "message": f"Unsupported message type: {msg_type}",
                    }
                )
    except WebSocketDisconnect:
        return
