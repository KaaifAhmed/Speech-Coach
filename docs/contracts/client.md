# Component Contract: Flutter Mobile Client

**Module:** Flutter Mobile Client  
**Phase:** Phase 3 — Component Design  
**Source:** [docs/architecture-monolith.md](../architecture-monolith.md)  

## 1. Responsibilities

- Mobile-first UI for Profile (`name`, `nativeLanguage`, `proficiencyLevel`, `interests`, `feedbackPreference`), Dashboard, Topic/Scenario Selection, Live Conversation, and Recap Cards (`NFR-02`).
- Microphone audio capture and AI audio playback.
- Non-intrusive display of in-conversation `CoachingMoment` items without interrupting speech (`FR-07`, `BR-03`).
- Recoverable error states on network or WebSocket failure (`FR-08`, `NFR-05`).

## 2. Client-Side State

```text
AppState
├── learner: LearnerProfile?
├── dashboard: ProgressDashboard?
├── activeSession: ActiveSessionState?
│   ├── sessionId: String
│   ├── topicOrScenario: String
│   ├── connectionStatus: "connecting" | "connected" | "reconnecting" | "error"
│   ├── isUserSpeaking: bool
│   ├── isAiSpeaking: bool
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
