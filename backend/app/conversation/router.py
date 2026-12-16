import base64
import logging
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, WebSocket, WebSocketDisconnect, status
from sqlalchemy.orm import Session
from websockets.exceptions import ConnectionClosed

from app.auth import get_current_learner_id, get_ws_learner_id
from app.conversation import service
from app.conversation.audio_debug import save_debug_audio_dump
from app.conversation.coaching_filter import should_deliver_coaching
from app.conversation.models import CoachingMoment, ConversationTurn
from app.conversation.provider import (
    CloudVoiceProvider,
    GEMINI_LIVE_STT_CONFIDENCE_PROXY,
    GeminiLiveConnectionClosedError,
    GeminiLiveConversation,
    ReplyAndCoachingResult,
    TranscriptionResult,
    get_voice_provider,
    pcm_to_wav,
)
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
from app.profile.service import LearnerContext, get_learner_context

router = APIRouter(tags=["conversation"])
logger = logging.getLogger(__name__)


async def _open_live_for_buffered_audio(
    provider: CloudVoiceProvider,
    learner_context: LearnerContext,
    history: list[Turn],
    audio_bytes: bytes,
) -> GeminiLiveConversation:
    conversation = await provider.open_live_conversation(learner_context, history)
    try:
        for offset in range(0, len(audio_bytes), 8192):
            await conversation.send_audio_chunk(audio_bytes[offset : offset + 8192])
    except (
        ConnectionClosed,
        ConnectionError,
        TimeoutError,
        GeminiLiveConnectionClosedError,
    ):
        await conversation.close()
        raise
    return conversation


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
async def end_session(
    session_id: UUID,
    learner_id: UUID = Depends(get_current_learner_id),
    db: Session = Depends(get_db),
) -> ConversationRecapResponse:
    recap = await service.end_session(db, session_id, learner_id)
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
    live_conversation = ephemeral_session_manager.take_live_conversation(session.id)
    if live_conversation is not None and live_conversation.is_closed:
        await live_conversation.close()
        live_conversation = None
    if live_conversation is None and isinstance(provider, CloudVoiceProvider):
        try:
            live_conversation = await provider.open_live_conversation(
                learner_ctx,
                state.history,
            )
        except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
            logger.warning("Could not open Gemini Live conversation: %s", exc)
    live_recovery_attempted = False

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
                if live_conversation is not None:
                    try:
                        await live_conversation.send_audio_chunk(chunk)
                    except GeminiLiveConnectionClosedError as exc:
                        logger.warning(
                            "Gemini Live closed while sending audio; reconnecting "
                            "and replaying the buffered turn: %s",
                            exc,
                        )
                        await live_conversation.close()
                        live_conversation = None
                        if not live_recovery_attempted:
                            live_recovery_attempted = True
                            try:
                                live_conversation = await _open_live_for_buffered_audio(
                                    provider,
                                    learner_ctx,
                                    state.history,
                                    bytes(state.audio_buffer),
                                )
                            except (
                                ConnectionClosed,
                                ConnectionError,
                                TimeoutError,
                                GeminiLiveConnectionClosedError,
                            ) as recovery_exc:
                                logger.warning(
                                    "Could not restore Gemini Live; the buffered "
                                    "turn will use the fallback: %s",
                                    recovery_exc,
                                )
                elif (
                    isinstance(provider, CloudVoiceProvider)
                    and not live_recovery_attempted
                ):
                    live_recovery_attempted = True
                    try:
                        live_conversation = await _open_live_for_buffered_audio(
                            provider,
                            learner_ctx,
                            state.history,
                            bytes(state.audio_buffer),
                        )
                    except (
                        ConnectionClosed,
                        ConnectionError,
                        TimeoutError,
                        GeminiLiveConnectionClosedError,
                    ) as recovery_exc:
                        logger.warning(
                            "Could not restore Gemini Live; the buffered turn will "
                            "use the fallback: %s",
                            recovery_exc,
                        )

            elif msg_type == "resync_context":
                raw_turns = message.get("recentTurns", [])
                turns = [Turn.model_validate(t) for t in raw_turns]
                ephemeral_session_manager.resync_context(session.id, turns)

            elif msg_type == "nudge_user":
                try:
                    nudge_text, nudge_audio = await provider.nudge_user(
                        in_memory_history=state.history,
                        learner_context=learner_ctx,
                    )
                    if not nudge_text.strip() or not nudge_audio:
                        raise RuntimeError(
                            "Voice provider returned an empty conversation nudge."
                        )
                except Exception:
                    logger.exception("Could not generate conversation nudge")
                    await websocket.send_json(
                        {
                            "type": "error",
                            "code": "NUDGE_FAILED",
                            "recoverable": True,
                            "message": "Could not generate a conversation nudge.",
                        }
                    )
                    continue

                ephemeral_session_manager.append_turn(session.id, "ai", nudge_text)
                db.add(
                    ConversationTurn(
                        session_id=session.id,
                        role="ai",
                        text=nudge_text,
                    )
                )
                db.commit()
                await websocket.send_json(
                    {
                        "type": "ai_response",
                        "text": nudge_text,
                        "audioBase64": base64.b64encode(nudge_audio).decode("ascii"),
                        "isNudge": True,
                    }
                )

            elif msg_type == "turn_end":
                live_recovery_attempted = False
                turn_result = None
                if live_conversation is not None:
                    input_transcription: list[str] = []
                    output_transcription: list[str] = []
                    response_pcm = bytearray()
                    try:
                        async for update in live_conversation.finish_audio_turn():
                            input_transcription.append(update.input_transcription)
                            output_transcription.append(update.output_transcription)
                            if update.audio_chunk:
                                response_pcm.extend(update.audio_chunk)
                                await websocket.send_json(
                                    {
                                        "type": "ai_audio_chunk",
                                        "pcmBase64": base64.b64encode(
                                            update.audio_chunk
                                        ).decode("ascii"),
                                    }
                                )
                    except GeminiLiveConnectionClosedError as exc:
                        logger.warning("Gemini Live connection ended mid-turn: %s", exc)
                        await live_conversation.close()
                        live_conversation = None
                        await websocket.send_json({"type": "ai_audio_reset"})
                    else:
                        if response_pcm:
                            try:
                                dump_path = await save_debug_audio_dump(
                                    session.id,
                                    pcm_to_wav(bytes(response_pcm)),
                                    "live-response",
                                )
                                logger.info(
                                    "Saved Gemini Live response audio to %s",
                                    dump_path,
                                )
                            except OSError:
                                logger.exception(
                                    "Could not save Gemini Live response audio dump"
                                )
                        ephemeral_session_manager.pop_audio_buffer(session.id)
                        stt_result = TranscriptionResult(
                            text="".join(input_transcription).strip(),
                            confidence=GEMINI_LIVE_STT_CONFIDENCE_PROXY,
                        )
                        reply_text = "".join(output_transcription).strip()
                        ai_result = ReplyAndCoachingResult(reply_text=reply_text)

                if live_conversation is None:
                    audio_bytes = ephemeral_session_manager.pop_audio_buffer(session.id)
                    try:
                        turn_result = await provider.respond_to_audio(
                            audio_bytes=audio_bytes,
                            in_memory_history=state.history,
                            learner_context=learner_ctx,
                        )
                    except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
                        logger.warning("Gemini Live retry failed: %s", exc)
                        await websocket.send_json(
                            {
                                "type": "error",
                                "code": "LIVE_CONNECTION_LOST",
                                "recoverable": True,
                                "message": "Voice service disconnected. Please try that turn again.",
                            }
                        )
                        continue
                    stt_result = turn_result.transcription
                    ai_result = turn_result.response
                    if (
                        isinstance(provider, CloudVoiceProvider)
                        and turn_result.audio_bytes
                    ):
                        try:
                            dump_path = await save_debug_audio_dump(
                                session.id,
                                turn_result.audio_bytes,
                                "retry-response",
                            )
                            logger.info(
                                "Saved Gemini Live retry audio to %s",
                                dump_path,
                            )
                        except OSError:
                            logger.exception(
                                "Could not save Gemini Live retry audio dump"
                            )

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

                if live_conversation is None:
                    await websocket.send_json(
                        {"type": "user_transcript", "text": stt_result.text}
                    )
                ephemeral_session_manager.append_turn(session.id, "learner", stt_result.text)
                db.add(ConversationTurn(session_id=session.id, role="learner", text=stt_result.text))

                ephemeral_session_manager.append_turn(session.id, "ai", ai_result.reply_text)
                db.add(ConversationTurn(session_id=session.id, role="ai", text=ai_result.reply_text))
                db.commit()

                if live_conversation is not None:
                    await websocket.send_json(
                        {"type": "user_transcript", "text": stt_result.text}
                    )
                    await websocket.send_json(
                        {
                            "type": "ai_response",
                            "text": ai_result.reply_text,
                            "audioStreamComplete": True,
                        }
                    )
                    ai_result = await provider.generate_reply_and_coaching(
                        in_memory_history=state.history[:-2],
                        learner_context=learner_ctx,
                        user_utterance=stt_result.text,
                        stt_confidence=stt_result.confidence or 0.0,
                    )
                    ai_result = ReplyAndCoachingResult(
                        reply_text=reply_text,
                        candidate_coaching=ai_result.candidate_coaching,
                    )
                else:
                    # Meaning-first: always send ai_response before coaching_moment (BR-01)
                    await websocket.send_json(
                        {
                            "type": "ai_response",
                            "text": ai_result.reply_text,
                            "audioBase64": base64.b64encode(
                                turn_result.audio_bytes
                            ).decode("ascii"),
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
                    moment_payload = CoachingMomentResponse.model_validate(moment).model_dump(
                        mode="json", by_alias=True
                    )
                    moment_payload["originalText"] = ai_result.candidate_coaching.original_text
                    moment_payload["suggestedText"] = ai_result.candidate_coaching.suggested_text
                    moment_payload["explanation"] = (
                        ai_result.candidate_coaching.explanation
                        or ai_result.candidate_coaching.guidance_summary
                    )
                    await websocket.send_json(
                        {
                            "type": "coaching_moment",
                            "moment": moment_payload,
                        }
                    )
                if live_conversation is None and isinstance(provider, CloudVoiceProvider):
                    try:
                        live_conversation = await provider.open_live_conversation(
                            learner_ctx,
                            state.history,
                        )
                    except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
                        logger.warning(
                            "Could not reopen Gemini Live conversation: %s",
                            exc,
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
    finally:
        if live_conversation is not None:
            await live_conversation.close()
