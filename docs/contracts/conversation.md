# Component Contract: Conversation Module

**Module:** Conversation Module  
**Phase:** Phase 3 — Component Design  
**Source:** [docs/architecture-monolith.md](../architecture-monolith.md)  

## 1. Responsibilities

- Own the full conversation lifecycle: starting (`ConversationSession`, topic/scenario selection), performing (live voice orchestration, Coaching Filter, `CoachingMoment`), and ending (`ConversationRecap`) (`FR-03`–`FR-19`, `BR-01`–`BR-07`).
- Abstract AI/Voice behind `VoiceConversationProvider` (dual-mode: **Cloud AI API** or **Local Models**).
- Keep raw audio and full transcripts **ephemeral** (never persisted to the database); discard on session end (`NFR-07`). To support mid-session reconnects without server-side persistence, the client may hold the active session's turn text in-memory/ephemeral local state and resync it on reconnect, discarding it once `ConversationRecap` is generated.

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
- `GET /api/topics` — Return curated topics/scenarios personalized by the authenticated learner's `interests` and `proficiencyLevel`, plus `"Open conversation"`.
- `POST /api/sessions` — Start a new session (`{ topicOrScenario }` → `201 ConversationSession`). `topicOrScenario` may be a suggested topic or a custom topic/scenario entered by the learner in the frontend.
- `POST /api/sessions/{id}/end` — End session, generate `ConversationRecap`, discard ephemeral audio/transcripts, notify Profile Module (`updateProgress`), and return `ConversationRecap`.
- `GET /api/sessions/{id}/recap` — Fetch `ConversationRecap` for a completed session.

### WebSocket (`WS /ws/sessions/{sessionId}`)
- **Auth:** `Authorization: Bearer <JWT>` header (or token query param).
- **Client → Server:** `audio_chunk` (`{ type, data }`), `turn_end` (`{ type }`), `resync_context` (`{ type, recentTurns }` on reconnect).
- **Server → Client:** `ai_response` (`{ type, text, audioBase64 }`), `coaching_moment` (`{ type, moment }`), `error` (`{ type, code, recoverable: true, message }`).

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

## 5. Coaching Filter Logic (`BR-01`–`BR-06`)

1. **Meaning First:** Always generate and send `ai_response` before or alongside any `coaching_moment`.
2. **Uncertainty Gate (`FR-15`, `BR-05`):** If `sttConfidence < 0.70` or `candidateCoaching.confidence < 0.75`, suppress `coaching_moment`.
3. **Preference & Frequency Gate (`FR-14`):**
   - `minimal`: max 1 coaching moment every 3–4 turns (high-impact clarity/grammar only).
   - `balanced`: max 1 coaching moment every 2 turns.
   - `detailed`: up to 1 coaching moment per turn if high-value.
4. **Level Gate (`FR-12`):** Beginners receive foundational grammar/clarity fixes; upper-intermediate learners also receive `naturalness_suggestion` items.
