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
- `POST /api/sessions` — Start a new session (`{ avatarId? }` → `201 { session: ConversationSession, greetingText, greetingAudioBase64 }`). `greetingAudioBase64` contains base64-encoded WAV audio. Immediately returns an AI greeting/hook tailored to the learner's `name`, `interests`, and `proficiencyLevel` (no manual topic-selection step).
- `POST /api/sessions/{id}/end` — End session, generate `ConversationRecap`, discard ephemeral audio/transcripts, notify Profile Module (`updateProgress`), and return `ConversationRecap`.
- `GET /api/sessions/{id}/recap` — Fetch `ConversationRecap` for a completed session.

### WebSocket (`WS /ws/sessions/{sessionId}`)
- **Auth:** `Authorization: Bearer <JWT>` header (or token query param).
- **Client → Server:** `audio_chunk` (`{ type, data }`), `turn_end` (`{ type }`), `resync_context` (`{ type, recentTurns }` on reconnect).
- **Server → Client:** `user_transcript` (`{ type, text }` for real-time bottom box), `ai_response` (`{ type, text, audioBase64 }`, where `audioBase64` contains base64-encoded WAV audio), `coaching_moment` (`{ type, moment }`), `error` (`{ type, code, recoverable: true, message }`).

## 4. Dual-Mode AI Abstraction (`VoiceConversationProvider`)

```text
interface VoiceConversationProvider {
  transcribe(audioBytes) -> { text: String, confidence: Float }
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
- **Gemini Live cloud flow:** `CloudVoiceProvider` uses the Google GenAI SDK's async Live API WebSocket with `gemini-4-live`. It sends mono 16 kHz PCM and enables input/output audio transcription; the model's 24 kHz PCM response is wrapped as WAV for the client. A Live interaction generates the spoken response and both transcript strings, replacing separate cloud STT and TTS calls. The latest ten text turns are included as conversation context.
- **Confidence limitation:** Gemini Live returns transcription text but no STT confidence score. Since the coaching uncertainty gate requires a score, coaching moments are suppressed in Live mode rather than assigning an invented confidence value.

## 5. Coaching Filter Logic (`BR-01`–`BR-06`)

1. **Meaning First:** Always generate and send `ai_response` before or alongside any `coaching_moment`.
2. **Uncertainty Gate (`FR-15`, `BR-05`):** If `sttConfidence < 0.70` or `candidateCoaching.confidence < 0.75`, suppress `coaching_moment`.
3. **Preference & Frequency Gate (`FR-14`):**
   - `minimal`: max 1 coaching moment every 3–4 turns (high-impact clarity/grammar only).
   - `balanced`: max 1 coaching moment every 2 turns.
   - `detailed`: up to 1 coaching moment per turn if high-value.
4. **Level Gate (`FR-12`):** Beginners receive foundational grammar/clarity fixes; upper-intermediate learners also receive `naturalness_suggestion` items.
