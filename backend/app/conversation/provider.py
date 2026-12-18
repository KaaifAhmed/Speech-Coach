import base64
import asyncio
import io
import wave
from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Literal

from google import genai
from google.genai import types
from langchain.chat_models import init_chat_model
from langchain_core.messages import AIMessage, HumanMessage, SystemMessage
from pydantic import BaseModel
from websockets.exceptions import ConnectionClosed

from app.config import settings
from app.conversation.schemas import Turn
from app.profile.service import LearnerContext


GEMINI_LIVE_STT_CONFIDENCE_PROXY = 0.70


class GeminiLiveConnectionClosedError(RuntimeError):
    """Raised when a Live connection ends before the current response completes."""


@dataclass(frozen=True)
class TranscriptionResult:
    text: str
    confidence: float | None


@dataclass(frozen=True)
class CompanionPersona:
    name: str
    tone_instruction: str
    google_persona_name: str


COMPANION_PERSONAS: dict[str, CompanionPersona] = {
    "avatar_1": CompanionPersona(
        name="Alex",
        tone_instruction="You are Alex, a friendly, curious, and approachable English speaking partner.",
        google_persona_name="Puck"
    ),
    "avatar_2": CompanionPersona(
        name="Emma",
        tone_instruction="You are Emma, a warm, supportive, and encouraging English speaking partner.",
        google_persona_name="Leda"
    ),
    "avatar_3": CompanionPersona(
        name="Jordan",
        tone_instruction="You are Jordan, a thoughtful, composed, and articulate English speaking partner.",
        google_persona_name="Enceladus"
    ),
}


def get_companion_persona(avatar_id: str) -> CompanionPersona:
    return COMPANION_PERSONAS.get(avatar_id, COMPANION_PERSONAS["avatar_1"])


@dataclass(frozen=True)
class CandidateCoaching:
    feedback_area: str
    guidance_type: str
    guidance_summary: str
    confidence: float
    original_text: str = ""
    suggested_text: str = ""
    explanation: str = ""


@dataclass(frozen=True)
class ReplyAndCoachingResult:
    reply_text: str
    candidate_coaching: CandidateCoaching | None = None


@dataclass(frozen=True)
class VoiceTurnResult:
    transcription: TranscriptionResult
    response: ReplyAndCoachingResult
    audio_bytes: bytes


@dataclass(frozen=True)
class _LiveResponse:
    input_text: str
    output_text: str
    audio_data: bytes


@dataclass(frozen=True)
class LiveTurnUpdate:
    input_transcription: str = ""
    output_transcription: str = ""
    audio_chunk: bytes = b""
    turn_complete: bool = False


class GeminiLiveConversation:
    def __init__(self, client, context_manager, session) -> None:
        self._client = client
        self._context_manager = context_manager
        self._session = session
        self._updates: asyncio.Queue[LiveTurnUpdate | Exception | None] = asyncio.Queue()
        self._receiver_task = asyncio.create_task(self._receive())
        self._closed = False
        self._cleanup_complete = False

    @property
    def is_closed(self) -> bool:
        return self._closed or self._receiver_task.done()

    async def send_audio_chunk(self, chunk: bytes) -> None:
        if self.is_closed:
            raise GeminiLiveConnectionClosedError("Gemini Live connection is closed.")
        try:
            await self._session.send_realtime_input(
                audio=types.Blob(data=chunk, mime_type="audio/pcm;rate=16000")
            )
        except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
            raise GeminiLiveConnectionClosedError(
                "Gemini Live connection closed while sending audio."
            ) from exc

    async def generate_text_response(self, text: str) -> _LiveResponse:
        await self._session.send_realtime_input(text=text)
        input_transcription: list[str] = []
        output_transcription: list[str] = []
        audio_chunks: list[bytes] = []
        async for update in self._read_turn():
            input_transcription.append(update.input_transcription)
            output_transcription.append(update.output_transcription)
            if update.audio_chunk:
                audio_chunks.append(update.audio_chunk)
        return _LiveResponse(
            input_text="".join(input_transcription),
            output_text="".join(output_transcription),
            audio_data=b"".join(audio_chunks),
        )

    async def finish_audio_turn(self):
        try:
            await self._session.send_realtime_input(audio_stream_end=True)
        except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
            raise GeminiLiveConnectionClosedError(
                "Gemini Live connection closed while ending the audio turn."
            ) from exc
        async for update in self._read_turn():
            yield update

    async def _read_turn(self):
        while True:
            update = await self._updates.get()
            if isinstance(update, Exception):
                raise update
            if update is None:
                raise GeminiLiveConnectionClosedError(
                    "Gemini Live closed before completing the audio turn."
                )
            yield update
            if update.turn_complete:
                break

    async def close(self) -> None:
        if self._cleanup_complete:
            return
        self._closed = True
        if not self._receiver_task.done():
            self._receiver_task.cancel()
            try:
                await self._receiver_task
            except asyncio.CancelledError:
                pass
        try:
            await self._context_manager.__aexit__(None, None, None)
        finally:
            await self._client.aio.aclose()
            self._cleanup_complete = True

    async def _receive(self) -> None:
        try:
            async for message in self._session.receive():
                content = message.server_content
                if content is None:
                    continue
                input_transcription = ""
                output_transcription = ""
                audio_chunks: list[bytes] = []
                if content.input_transcription:
                    input_transcription = content.input_transcription.text or ""
                if content.output_transcription:
                    output_transcription = content.output_transcription.text or ""
                if content.model_turn:
                    for part in content.model_turn.parts or []:
                        if part.inline_data and part.inline_data.data:
                            data = part.inline_data.data
                            audio_chunks.append(
                                base64.b64decode(data, validate=True)
                                if isinstance(data, str)
                                else bytes(data)
                            )
                if audio_chunks:
                    for index, chunk in enumerate(audio_chunks):
                        await self._updates.put(
                            LiveTurnUpdate(
                                input_transcription=input_transcription if index == 0 else "",
                                output_transcription=output_transcription if index == 0 else "",
                                audio_chunk=chunk,
                                turn_complete=content.turn_complete and index == len(audio_chunks) - 1,
                            )
                        )
                else:
                    await self._updates.put(
                        LiveTurnUpdate(
                            input_transcription=input_transcription,
                            output_transcription=output_transcription,
                            turn_complete=bool(content.turn_complete),
                        )
                    )
                if content.turn_complete:
                    continue
        except asyncio.CancelledError:
            raise
        except (ConnectionClosed, ConnectionError, TimeoutError) as exc:
            await self._updates.put(
                GeminiLiveConnectionClosedError(
                    "Gemini Live connection closed before completing the response."
                )
            )
        except Exception as exc:
            await self._updates.put(exc)
        finally:
            self._closed = True
            await self._updates.put(None)


def pcm_to_wav(pcm_data: bytes) -> bytes:
    if len(pcm_data) % 2:
        raise RuntimeError("Gemini Live returned an incomplete PCM audio frame.")
    audio = io.BytesIO()
    with wave.open(audio, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(24000)
        wav.writeframes(pcm_data)
    return audio.getvalue()


class VoiceConversationProvider(ABC):
    """Dual-mode AI/Voice abstraction (Cloud AI APIs or Local Models)."""

    @abstractmethod
    async def generate_greeting(
        self,
        learner_context: LearnerContext,
    ) -> str:
        """Generate an immediate personalized AI greeting/hook for a new session."""

    @abstractmethod
    async def transcribe(self, audio_bytes: bytes) -> TranscriptionResult:
        """Transcribe learner audio bytes into text."""

    @abstractmethod
    async def generate_reply_and_coaching(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
        user_utterance: str,
        stt_confidence: float,
    ) -> ReplyAndCoachingResult:
        """Generate a meaning-first conversational reply and optional candidate coaching."""

    @abstractmethod
    async def synthesize_speech(self, text: str, avatar_id: str = "avatar_1") -> bytes:
        """Synthesize AI reply text into audio bytes."""

    async def generate_greeting_audio(
        self,
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        greeting = await self.generate_greeting(learner_context)
        return greeting, await self.synthesize_speech(
            greeting, avatar_id=learner_context.selected_avatar_id
        )

    @abstractmethod
    async def nudge_user(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        """Generate a gentle spoken prompt for a learner who has not started speaking."""

    async def respond_to_audio(
        self,
        audio_bytes: bytes,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> VoiceTurnResult:
        transcription = await self.transcribe(audio_bytes)
        if not transcription.text:
            return VoiceTurnResult(
                transcription=transcription,
                response=ReplyAndCoachingResult(reply_text=""),
                audio_bytes=b"",
            )
        response = await self.generate_reply_and_coaching(
            in_memory_history=in_memory_history,
            learner_context=learner_context,
            user_utterance=transcription.text,
            stt_confidence=transcription.confidence or 0.0,
        )
        audio = await self.synthesize_speech(
            response.reply_text, avatar_id=learner_context.selected_avatar_id
        )
        return VoiceTurnResult(transcription, response, audio)


class MockVoiceProvider(VoiceConversationProvider):
    """Deterministic provider for local development and automated testing."""

    async def generate_greeting(
        self,
        learner_context: LearnerContext,
    ) -> str:
        return (
            f"Hi {learner_context.name}! "
            "What would you like to talk about today?"
        )

    async def nudge_user(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        _ = (in_memory_history, learner_context)
        text = "Whenever you're ready, I'd love to hear what you think."
        return text, await self.synthesize_speech(text)

    async def transcribe(self, audio_bytes: bytes) -> TranscriptionResult:
        if not audio_bytes:
            return TranscriptionResult(text="", confidence=0.0)
        return TranscriptionResult(
            text="I goed to the store yesterday to buy some groceries.",
            confidence=0.92,
        )

    async def generate_reply_and_coaching(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
        user_utterance: str,
        stt_confidence: float,
    ) -> ReplyAndCoachingResult:
        _ = (in_memory_history, learner_context, stt_confidence)
        coaching = CandidateCoaching(
            feedback_area="grammar",
            guidance_type="correction",
            guidance_summary="Use 'went' instead of 'goed' for the past tense of 'go'.",
            confidence=0.95,
            original_text="I *goed* to the store.",
            suggested_text="I *went* to the store.",
            explanation="Use 'went' instead of 'goed' for the past tense of 'go'.",
        )
        return ReplyAndCoachingResult(
            reply_text=f"Nice! What did you pick up at the store? ({user_utterance[:30]})",
            candidate_coaching=coaching,
        )

    async def synthesize_speech(self, text: str, avatar_id: str = "avatar_1") -> bytes:
        _ = (text, avatar_id)
        audio = io.BytesIO()
        with wave.open(audio, "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(24000)
            wav.writeframes(bytes(4800))
        return audio.getvalue()


class _CandidateCoachingOutput(BaseModel):
    feedbackArea: Literal["grammar", "vocabulary", "naturalness", "communication_clarity"]
    guidanceType: Literal["correction", "naturalness_suggestion"]
    guidanceSummary: str
    confidence: float
    originalText: str = ""
    suggestedText: str = ""
    explanation: str = ""


class _ReplyAndCoachingOutput(BaseModel):
    replyText: str
    candidateCoaching: _CandidateCoachingOutput | None = None


class _NudgeOutput(BaseModel):
    message: str


class CloudVoiceProvider(VoiceConversationProvider):
    """Gemini Live audio provider with a separate structured coaching model."""

    def __init__(self) -> None:
        kwargs = {}
        if settings.llm_provider == "google_genai" and settings.gemini_api_key:
            kwargs["api_key"] = settings.gemini_api_key
        self._llm = init_chat_model(
            model=settings.llm_model,
            model_provider=settings.llm_provider,
            **kwargs,
        )

    async def open_live_conversation(
        self,
        learner_context: LearnerContext,
        history: list[Turn],
    ) -> GeminiLiveConversation:
        ai_avatar: CompanionPersona = get_companion_persona(learner_context.selected_avatar_id)
        client = genai.Client(
            api_key=settings.gemini_api_key or None,
            http_options={"api_version": "v1beta"},
        )
        config = types.LiveConnectConfig(
            response_modalities=[types.Modality.AUDIO],
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(
                        # voice_name="Algenib"
                        voice_name=ai_avatar.google_persona_name
                    )
                ),
            ),
            system_instruction=(
                "You are TalkingBud, a friendly English conversation partner. "
                f"The learner is {learner_context.name}, level "
                f"{learner_context.proficiency_level}, with interests "
                f"{', '.join(learner_context.interests)}. Feedback preference: "
                f"{learner_context.feedback_preference}. Respond naturally and "
                "briefly to the learner's meaning. Speak in clear, accessible English. "
                "Do not give grammar corrections or coaching advice in your spoken reply."
            ),
            input_audio_transcription=types.AudioTranscriptionConfig(),
            output_audio_transcription=types.AudioTranscriptionConfig(),
        )
        # print(learner_context.selected_avatar_id)
        # print(ai_avatar)
        context_manager = client.aio.live.connect(
            model=settings.gemini_live_model,
            config=config,
        )
        session = None
        entered = False
        initialized = False
        try:
            session = await context_manager.__aenter__()
            entered = True
            if history:
                await session.send_client_content(
                    turns=[
                        types.Content(
                            role="user" if turn.role == "learner" else "model",
                            parts=[types.Part(text=turn.text)],
                        )
                        for turn in history[-10:]
                    ],
                    turn_complete=False,
                )
            initialized = True
        finally:
            if not initialized:
                if entered:
                    await context_manager.__aexit__(None, None, None)
                await client.aio.aclose()
        assert session is not None
        return GeminiLiveConversation(client, context_manager, session)

    async def generate_greeting(
        self,
        learner_context: LearnerContext,
    ) -> str:
        greeting, _ = await self.generate_greeting_audio(learner_context)
        return greeting

    async def generate_greeting_audio(
        self,
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        prompt = (
            f"Greet {learner_context.name}, an {learner_context.proficiency_level} "
            f"English learner who is interested in {', '.join(learner_context.interests)}. "
            "Open a natural conversation in one or two short, warm sentences."
        )
        result = await self._run_live_exchange(
            system_instruction=(
                "You are SpeechCoach, a friendly English conversation partner. "
                "Speak naturally and clearly using short, accessible sentences."
            ),
            text=prompt,
        )
        if not result.output_text or not result.audio_data:
            raise RuntimeError("Gemini Live did not return greeting text and audio.")
        return result.output_text.strip(), pcm_to_wav(result.audio_data)

    async def nudge_user(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        previous_ai_message = next(
            (turn.text for turn in reversed(in_memory_history) if turn.role == "ai"),
            "",
        )
        messages = [
            SystemMessage(
                content=(
                    "You are a warm, gentle English conversation partner. The learner "
                    "has not responded yet. Briefly and casually repeat your last "
                    "question or invite them to share a thought, without mentioning "
                    "their silence or pressuring them. Use one short sentence and "
                    "make it easy for them to reply."
                )
            ),
            HumanMessage(
                content=(
                    f"Learner: {learner_context.name}, level: "
                    f"{learner_context.proficiency_level}. "
                    f"Your last message: {previous_ai_message or '(no previous message)'}"
                )
            ),
        ]
        result: _NudgeOutput = await self._llm.with_structured_output(
            _NudgeOutput
        ).ainvoke(messages)
        nudge_text = result.message.strip()
        if not nudge_text:
            raise RuntimeError("The language model returned an empty conversation nudge.")
        audio = await self.synthesize_speech(
            nudge_text,
            avatar_id=learner_context.selected_avatar_id,
        )
        return nudge_text, audio

    async def transcribe(self, audio_bytes: bytes) -> TranscriptionResult:
        if not audio_bytes:
            return TranscriptionResult(text="", confidence=None)
        result = await self._run_live_exchange(
            system_instruction="Transcribe the learner's speech accurately.",
            audio_bytes=audio_bytes,
        )
        return TranscriptionResult(text=result.input_text.strip(), confidence=None)

    async def respond_to_audio(
        self,
        audio_bytes: bytes,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> VoiceTurnResult:
        if not audio_bytes:
            return VoiceTurnResult(
                transcription=TranscriptionResult(text="", confidence=None),
                response=ReplyAndCoachingResult(reply_text=""),
                audio_bytes=b"",
            )

        history = "\n".join(
            f"{'Learner' if turn.role == 'learner' else 'SpeechCoach'}: {turn.text}"
            for turn in in_memory_history[-10:]
        )
        result = await self._run_live_exchange(
            system_instruction=(
                "You are SpeechCoach, a friendly English conversation partner. "
                f"The learner is {learner_context.name}, level "
                f"{learner_context.proficiency_level}, with interests "
                f"{', '.join(learner_context.interests)}. Feedback preference: "
                f"{learner_context.feedback_preference}. Use the recent conversation "
                "to respond naturally and briefly to the learner's meaning. "
                "Speak in clear, accessible English. Do not give grammar corrections "
                "or coaching advice in your spoken reply.\n"
                f"Recent conversation:\n{history or '(no previous turns)'}"
            ),
            audio_bytes=audio_bytes,
        )
        transcript = result.input_text.strip()
        if not transcript:
            return VoiceTurnResult(
                transcription=TranscriptionResult(text="", confidence=None),
                response=ReplyAndCoachingResult(reply_text=""),
                audio_bytes=b"",
            )
        if not result.output_text or not result.audio_data:
            raise RuntimeError("Gemini Live did not return response text and audio.")

        coaching_result = await self.generate_reply_and_coaching(
            in_memory_history=in_memory_history,
            learner_context=learner_context,
            user_utterance=transcript,
            stt_confidence=GEMINI_LIVE_STT_CONFIDENCE_PROXY,
        )
        return VoiceTurnResult(
            transcription=TranscriptionResult(
                text=transcript,
                confidence=GEMINI_LIVE_STT_CONFIDENCE_PROXY,
            ),
            response=ReplyAndCoachingResult(
                reply_text=result.output_text.strip(),
                candidate_coaching=coaching_result.candidate_coaching,
            ),
            audio_bytes=pcm_to_wav(result.audio_data),
        )

    async def generate_reply_and_coaching(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
        user_utterance: str,
        stt_confidence: float,
    ) -> ReplyAndCoachingResult:
        system_prompt = (
            f"You are SpeechCoach, a friendly English conversation partner.\n"
            f"Learner: {learner_context.name}, level={learner_context.proficiency_level}, "
            f"interests={learner_context.interests}, "
            f"feedbackPreference={learner_context.feedback_preference}.\n"
            f"Latest utterance sttConfidence={stt_confidence:.2f}.\n"
            "Respond naturally to the meaning first, then optionally provide at most one "
            "gentle candidateCoaching item. Avoid providing any coaching if you aren't sure about "
            "what the user said, or the rule. Coach only according to the learner's level."
        )
        messages: list[SystemMessage | HumanMessage | AIMessage] = [
            SystemMessage(content=system_prompt)
        ]
        for turn in in_memory_history[-10:]:
            if turn.role == "learner":
                messages.append(HumanMessage(content=turn.text))
            else:
                messages.append(AIMessage(content=turn.text))
        messages.append(HumanMessage(content=user_utterance))

        structured_llm = self._llm.with_structured_output(_ReplyAndCoachingOutput)
        result: _ReplyAndCoachingOutput = await structured_llm.ainvoke(messages)
        coaching = (
            CandidateCoaching(
                feedback_area=result.candidateCoaching.feedbackArea,
                guidance_type=result.candidateCoaching.guidanceType,
                guidance_summary=result.candidateCoaching.guidanceSummary,
                confidence=result.candidateCoaching.confidence,
                original_text=result.candidateCoaching.originalText,
                suggested_text=result.candidateCoaching.suggestedText,
                explanation=result.candidateCoaching.explanation or result.candidateCoaching.guidanceSummary,
            )
            if result.candidateCoaching
            else None
        )
        return ReplyAndCoachingResult(
            reply_text=result.replyText.strip(),
            candidate_coaching=coaching,
        )

    async def synthesize_speech(self, text: str, avatar_id: str = "avatar_1") -> bytes:
        result = await self._run_live_exchange(
            system_instruction=(
                "Speak the user's provided text verbatim, without adding or removing words."
            ),
            text=text,
            avatar_id=avatar_id,
        )
        if not result.audio_data:
            raise RuntimeError("Gemini Live did not return synthesized audio.")
        return pcm_to_wav(result.audio_data)

    async def _run_live_exchange(
        self,
        *,
        system_instruction: str,
        text: str | None = None,
        audio_bytes: bytes | None = None,
        avatar_id: str = "avatar_1",
    ) -> _LiveResponse:
        ai_avatar: CompanionPersona = get_companion_persona(avatar_id)
        client = genai.Client(
            api_key=settings.gemini_api_key or None,
            http_options={"api_version": "v1beta"},
        )
        input_transcription: list[str] = []
        output_transcription: list[str] = []
        audio_parts: list[bytes] = []
        try:
            config = types.LiveConnectConfig(
                response_modalities=[types.Modality.AUDIO],
                speech_config=types.SpeechConfig(
                    voice_config=types.VoiceConfig(
                        prebuilt_voice_config=types.PrebuiltVoiceConfig(
                            voice_name=ai_avatar.google_persona_name
                        )
                    )
                ),
                system_instruction=f"{system_instruction}\n\n{ai_avatar.tone_instruction}".strip(),
                input_audio_transcription=types.AudioTranscriptionConfig(),
                output_audio_transcription=types.AudioTranscriptionConfig(),
            )
            print(ai_avatar)
            async with client.aio.live.connect(
                model=settings.gemini_live_model,
                config=config,
            ) as session:
                if audio_bytes is not None:
                    await session.send_realtime_input(
                        audio=types.Blob(
                            data=audio_bytes,
                            mime_type="audio/pcm;rate=16000",
                        )
                    )
                    await session.send_realtime_input(audio_stream_end=True)
                elif text is not None:
                    await session.send_realtime_input(text=text)
                else:
                    raise ValueError("Gemini Live requires text or audio input.")

                async for message in session.receive():
                    content = message.server_content
                    if content is None:
                        continue
                    if content.input_transcription:
                        input_transcription.append(content.input_transcription.text or "")
                    if content.output_transcription:
                        output_transcription.append(content.output_transcription.text or "")
                    if content.model_turn:
                        for part in content.model_turn.parts or []:
                            if part.inline_data and part.inline_data.data:
                                data = part.inline_data.data
                                audio_parts.append(
                                    base64.b64decode(data, validate=True)
                                    if isinstance(data, str)
                                    else bytes(data)
                                )
                    if content.turn_complete:
                        break
        finally:
            await client.aio.aclose()

        return _LiveResponse(
            input_text="".join(input_transcription),
            output_text="".join(output_transcription),
            audio_data=b"".join(audio_parts),
        )


class LocalVoiceProvider(VoiceConversationProvider):
    """Placeholder adapter for local/self-hosted STT/TTS + local LLM."""

    async def generate_greeting(
        self,
        learner_context: LearnerContext,
    ) -> str:
        raise NotImplementedError("LocalVoiceProvider.generate_greeting is not configured yet.")

    async def nudge_user(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
    ) -> tuple[str, bytes]:
        raise NotImplementedError("LocalVoiceProvider.nudge_user is not configured yet.")

    async def transcribe(self, audio_bytes: bytes) -> TranscriptionResult:
        raise NotImplementedError("LocalVoiceProvider.transcribe is not configured yet.")

    async def generate_reply_and_coaching(
        self,
        in_memory_history: list[Turn],
        learner_context: LearnerContext,
        user_utterance: str,
        stt_confidence: float,
    ) -> ReplyAndCoachingResult:
        raise NotImplementedError("LocalVoiceProvider.generate_reply_and_coaching is not configured yet.")

    async def synthesize_speech(self, text: str, avatar_id: str = "avatar_1") -> bytes:
        raise NotImplementedError("LocalVoiceProvider.synthesize_speech is not configured yet.")


def get_voice_provider() -> VoiceConversationProvider:
    mode = settings.voice_provider_mode.lower()
    if mode == "cloud":
        return CloudVoiceProvider()
    if mode == "local":
        return LocalVoiceProvider()
    return MockVoiceProvider()
