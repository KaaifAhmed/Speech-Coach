# Component Contract: Flutter Mobile Client

**Module:** Flutter Mobile Client  
**Phase:** Phase 3 — Component Design  
**Source:** [docs/architecture-monolith.md](../architecture-monolith.md)  

## 1. Responsibilities

- **Main Home = Conversation Page (`FR-03`):** Opens directly to the live conversation view with an **animated AI avatar** (synchronized to conversational activity) that immediately greets and prompts the learner to start talking.
- **Profile Page:** Manages learner profile details and **AI avatar selection**.
- Microphone audio capture and **spoken AI audio playback (TTS)** synchronized with the avatar's visual state (`FR-03a`).
- **Real-time transcription box** at the bottom of the conversation page showing live user and AI text (`FR-03a`).
- **Top-left hamburger sidebar** showing previous conversations and high-level analytics (`FR-03b`).
- Non-intrusive display of in-conversation `CoachingMoment` items without interrupting speech (`FR-07`, `BR-03`).
- Recoverable error states on network or WebSocket failure (`FR-08`, `NFR-05`).

## 2. Client-Side State

```text
AppState
├── learner: LearnerProfile?
├── selectedAvatarId: String
├── dashboard: ProgressDashboard?
├── activeSession: ActiveSessionState?
│   ├── sessionId: String
│   ├── avatarState: String // e.g., idle, greeting, listening, speaking (implementation-defined)
│   ├── connectionStatus: "connecting" | "connected" | "reconnecting" | "error"
│   ├── isUserSpeaking: bool
│   ├── isAiSpeaking: bool
│   ├── liveTranscript: List<TranscriptEntry> // ephemeral, discarded on session end
│   └── coachingMoments: List<CoachingMoment>
└── latestRecap: ConversationRecap?
```

## 3. Backend Interfaces Consumed

All authenticated requests include `Authorization: Bearer <JWT>`.

- **Profile Module (REST/JSON):**
  - `POST /api/learners` (registration, returns JWT)
  - `GET /api/profile`, `PATCH /api/profile`
  - `GET /api/dashboard`
  - `POST /api/feedback-flags`
- **Conversation Module (REST/JSON + WebSocket):**
  - `GET /api/topics`
  - `POST /api/sessions` (supports suggested or learner-entered custom `topicOrScenario`), `POST /api/sessions/{id}/end`, `GET /api/sessions/{id}/recap`
  - `WS /ws/sessions/{sessionId}` (bidirectional audio/control frames, including `resync_context` on reconnect)

## 4. Key UI & Interaction Logic

1. **No-Interruption Rule (`FR-07`, `BR-03`):**
   - While `isUserSpeaking == true`, any incoming `coaching_moment` event is queued and rendered only after the user finishes their turn.
2. **Recoverable Failure (`FR-08`, `NFR-05`):**
   - If the WebSocket drops mid-session, show a non-destructive banner with **Retry Connection** and **End & Save Session** actions.
3. **Feedback Flagging (`FR-16`, `FR-20`):**
   - Each `CoachingMoment` and `ConversationRecap` item has a subtle "Not helpful / Inaccurate" action that calls `POST /api/feedback-flags`.
