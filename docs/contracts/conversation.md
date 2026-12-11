# Component Contract: Conversation Module

**Module:** Conversation Module  
**Phase:** Phase 3 — Component Design  
**Source:** [docs/architecture-monolith.md](../architecture-monolith.md)  

## 1. Responsibilities

- Own the full conversation lifecycle: starting (`ConversationSession`, topic/scenario selection), performing (live voice orchestration, Coaching Filter, `CoachingMoment`), and ending (`ConversationRecap`) (`FR-03`–`FR-19`, `BR-01`–`BR-07`).
- Abstract AI/Voice behind `VoiceConversationProvider` (dual-mode: **Cloud AI API** or **Local Models**).
- Persist conversation turns/transcripts in the SQL database so learners can browse previous conversations in the sidebar (raw audio need not be retained).

## 2. Data Models (SQL)

### `ConversationSession`
| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` (PK) | Unique session ID |
| `learnerId` | `UUID` (FK → `Learner`) | Owner |
| `topicOrScenario` | `String` | Selected or suggested topic |
| `startedAt` | `DateTime` | UTC timestamp |
| `endedAt` | `DateTime?` | Null while active |
| `durationSeconds` | `Int` | Default `0` until ended |
| `status` | `Enum` | `"active" \| "completed" \| "interrupted"` |

### `CoachingMoment`
| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` (PK) | Unique coaching moment ID |
| `sessionId` | `UUID` (FK → `ConversationSession`) | Parent session |
| `feedbackArea` | `Enum` | `"grammar" \| "vocabulary" \| "naturalness" \| "communication_clarity"` |
| `guidanceType` | `Enum` | `"correction" \| "naturalness_suggestion"` (`FR-13`, `BR-06`) |
| `guidanceSummary` | `String` | Brief, polite guidance shown to learner |
| `learnerLevelContext` | `String` | Proficiency level at time of feedback |
| `shownAt` | `DateTime` | UTC timestamp |
| `learnerFeedbackStatus` | `Enum` | `"none" \| "helpful" \| "unhelpful_or_inaccurate"` (`FR-16`) |

### `ConversationRecap`
| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` (PK) | Unique recap ID |
| `sessionId` | `UUID` (FK → `ConversationSession`, unique) | Parent session |
| `selectedImprovementSummaries` | `JSON Array<String>` | Top 1–3 improvements (`FR-18`) |
| `positiveObservation` | `String` | At least one strength (`FR-17`) |
| `nextFocus` | `String` | Suggested next focus |
| `createdAt` | `DateTime` | UTC timestamp |

## 3. REST & WebSocket Interfaces

All REST endpoints and WebSocket connections require `Authorization: Bearer <JWT>`, with `learnerId` derived from the verified token.

### REST
- `POST /api/sessions` — Start a new session (`{ avatarId? }` → `201 { session: ConversationSession, greetingText, greetingAudioBase64 }`). Any existing active sessions owned by the learner are completed first through the standard completion flow (recap generation, ephemeral-state cleanup, and progress update). `greetingAudioBase64` contains base64-encoded WAV audio. Immediately returns an AI greeting/hook tailored to the learner's `name`, `interests`, and `proficiencyLevel` (no manual topic-selection step).
- `POST /api/sessions/{id}/end` — End session, close any pending Gemini Live connection, generate `ConversationRecap`, discard ephemeral audio/transcripts, notify Profile Module (`updateProgress`), and return `ConversationRecap`.
- `GET /api/sessions/{id}/recap` — Fetch `ConversationRecap` for a completed session.

### WebSocket (`WS /ws/sessions/{sessionId}`)
- **Auth:** `Authorization: Bearer <JWT>` header (or token query param).
- **Client → Server:** `audio_chunk` (`{ type, data }`), `turn_end` (`{ type }`), `resync_context` (`{ type, recentTurns }` on reconnect).
- **Server → Client:** `user_transcript` (`{ type, text }` for real-time bottom box), `ai_audio_chunk` (`{ type, pcmBase64 }`, a base64-encoded mono 24 kHz PCM chunk), `ai_audio_reset` (discard buffered streamed audio when a Live connection fails and the turn is retried), `ai_response` (`{ type, text, audioStreamComplete: true }` after all streamed PCM chunks, or `{ type, text, audioBase64 }` for non-streaming providers), `coaching_moment` (`{ type, moment }`), `error` (`{ type, code, recoverable: true, message }`).

## 4. Dual-Mode AI Abstraction (`VoiceConversationProvider`)

```text
interface VoiceConversationProvider {
  generateGreetingAudio(learnerContext) -> { text: String, audioBytes: Bytes }
  respondToAudio(audioBytes, inMemoryHistory, learnerContext) -> {
    transcription: { text: String, confidence: Float? },
    response: { replyText: String, candidateCoaching: Coaching? },
    audioBytes: Bytes
  }
  transcribe(audioBytes) -> { text: String, confidence: Float? }
  generateReplyAndCoaching(
    inMemoryHistory: List<Turn>,
    learnerContext: { name, proficiencyLevel, interests, feedbackPreference },
    userUtterance: String,
    sttConfidence: Float
  ) -> {
    replyText: String,
    candidateCoaching: {
      feedbackArea: Enum,
      guidanceType: Enum,
      guidanceSummary: String,
      confidence: Float
    }?
  }
  synthesizeSpeech(text: String) -> audioBytes
}
```
- **Implementations:** `CloudVoiceProvider` (online APIs) and `LocalVoiceProvider` (local STT/TTS + local LLM), selected via server config.
- **Gemini Live cloud flow:** `CloudVoiceProvider` opens one Google GenAI SDK async Live API WebSocket to generate the session greeting, then reuses that connection for the conversation WebSocket. It sends each mono 16 kHz PCM microphone chunk as it arrives and enables input/output audio transcription. Model audio is forwarded to the client as raw mono 24 kHz PCM chunks; the client concatenates them and wraps the complete response in one WAV before playback, avoiding per-chunk player restarts at the cost of waiting for generation to complete. The latest ten text turns seed Live context when a new connection is required. If a socket ends before a turn completes, the backend retries that turn from buffered microphone audio on a fresh Live exchange, resets any buffered audio on the client, and attempts to restore the persistent connection for the next turn. Coaching generation starts after the streamed reply is sent.
- **Audio diagnostics:** Gemini Live greeting and response WAV files are saved under `backend/audio_dumps/` by default. `SPEECHCOACH_DEBUG_AUDIO_DUMP_DIR` can override the output directory. Audio dumps may contain personal speech; remove them after debugging.
- The Flutter conversation screen retains the latest complete audio response assembled from received PCM chunks. Use the app-bar download control to export those exact client-side WAV bytes for comparison with the backend dump.
- **Confidence limitation and coaching exception:** Gemini Live returns transcription text but no STT confidence score. For Live transcripts only, the cloud provider assigns a documented synthetic STT confidence proxy of `0.70` (the existing minimum threshold). This is not a Gemini score, calibrated probability, or evidence that a transcript is accurate. It permits candidate coaching to proceed to the existing coaching-confidence, learner-level, preference, and frequency gates. Coaching candidates are generated separately from the Live spoken reply.

## 5. Coaching Filter Logic (`BR-01`–`BR-06`)

1. **Meaning First:** Always generate and send `ai_response` before or alongside any `coaching_moment`.
2. **Uncertainty Gate (`FR-15`, `BR-05`):** If `sttConfidence < 0.70` or `candidateCoaching.confidence < 0.75`, suppress `coaching_moment`.
3. **Preference & Frequency Gate (`FR-14`):**
   - `minimal`: max 1 coaching moment every 3–4 turns (high-impact clarity/grammar only).
   - `balanced`: max 1 coaching moment every 2 turns.
   - `detailed`: up to 1 coaching moment per turn if high-value.
4. **Level Gate (`FR-12`):** Beginners receive foundational grammar/clarity fixes; upper-intermediate learners also receive `naturalness_suggestion` items.
