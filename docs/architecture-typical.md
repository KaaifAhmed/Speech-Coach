# SpeechCoach Solution Architecture

**Version:** 0.1  
**Status:** Phase 2 — Solution Design  
**Source:** [docs/srs.md](srs.md)  

## 1. Architectural Overview

SpeechCoach uses a modular client-server architecture with a provider-agnostic AI/Voice boundary. This separates user-facing flows (live conversation, recap, dashboard) from conversational orchestration, coaching logic, and derived progress storage.

```text
┌──────────────────────────────────────────────────────────┐
│                  Mobile-First Client                     │
│  Conversation UI  │  Recap Cards  │  Dashboard & Profile │
└─────────┬─────────────────┬──────────────────┬───────────┘
          │ Audio / WS      │ REST / JSON      │ REST / JSON
          ▼                 ▼                  ▼
┌──────────────────────────────────────────────────────────┐
│                    Backend API Server                    │
│                                                          │
│  1. Session & Profile Module (FR-01–04)                  │
│     - Learner profile, level, feedback preferences       │
│     - Topic/scenario selection & session lifecycle       │
│                                                          │
│  2. Live Conversation & Coaching Engine (FR-05–16)       │
│     - Voice/text orchestration + AI partner prompt       │
│     - Level-aware, uncertainty-aware coaching filter     │
│     - Ensures meaning-first & no-interruption (BR-01–03) │
│                                                          │
│  3. Recap & Progress Module (FR-17–24)                   │
│     - Post-session recap card generation                 │
│     - ProgressAggregate computation (activity + trends)  │
│     - Unhelpful-feedback flagging                        │
└─────────┬────────────────────────────────────┬───────────┘
          │                                    │
          ▼                                    ▼
┌──────────────────────┐           ┌───────────────────────┐
│   AI / Voice Layer   │           │   Application DB      │
│  (Provider-agnostic) │           │  (Derived data only)  │
│  - Speech-to-Text    │           │  - Learner            │
│  - LLM (Chat/Coach)  │           │  - ConversationSession│
│  - Text-to-Speech    │           │  - CoachingMoment     │
└──────────────────────┘           │  - ConversationRecap  │
                                   │  - ProgressAggregate  │
                                   └───────────────────────┘
```

## 2. Module Responsibilities & Requirements Mapping

### 2.1 Mobile-First Client
- **Responsibilities:**
  - Microphone capture, audio playback, and live conversation UI (`NFR-02`).
  - Profile setup and feedback-preference controls (`FR-01`, `FR-14`).
  - Topic/scenario selection or suggestion (`FR-03`).
  - Non-intrusive display of in-conversation coaching and unhelpful-feedback reporting (`FR-07`, `FR-10`, `FR-16`).
  - Post-conversation recap cards (`FR-17`–`FR-20`) and progress dashboard (`FR-21`–`FR-23`).
  - Recoverable error states when live interaction fails (`FR-08`, `NFR-05`).
- **Boundaries:** Communicates with the Backend API Server via REST/JSON for profile, session setup, recap, and dashboard, and via WebSocket/streaming or turn-based audio endpoints for live conversation.

### 2.2 Session & Profile Module
- **Responsibilities:**
  - Create, read, and update `Learner` profiles (`nativeLanguage`, `targetLanguage = "en"`, `proficiencyLevel`, `feedbackPreference`) (`FR-01`, `FR-02`).
  - Provide curated/suggested topics and scenarios (`FR-03`).
  - Manage `ConversationSession` lifecycle (`active`, `completed`, `interrupted`/`failed`) (`FR-04`, `NFR-05`).
- **Boundaries:** Owns `Learner` and `ConversationSession` persistence. Exposes profile and session context to the Live Conversation & Coaching Engine.

### 2.3 Live Conversation & Coaching Engine
- **Responsibilities:**
  - Orchestrate multi-turn voice interaction (`FR-05`, `FR-06`).
  - Enforce **meaning-first** responses (`BR-02`) and **no-interruption** while the learner is speaking (`FR-07`, `BR-03`).
  - Apply the **Coaching Filter** (`FR-10`–`FR-15`, `BR-04`–`BR-06`):
    - Select only high-value, level-appropriate issues (`grammar`, `vocabulary`, `naturalness`, `communication_clarity`).
    - Distinguish corrections from optional naturalness suggestions (`FR-13`, `BR-06`).
    - Suppress confident corrections when speech/intent confidence is low (`FR-15`, `BR-05`).
    - Respect `feedbackPreference` (frequency/directness) (`FR-14`).
  - Emit `CoachingMoment` records for guidance shown during the session.
- **Boundaries:** Calls the AI / Voice Layer through a provider-agnostic `VoiceConversationProvider` interface. Never writes raw audio or full transcripts to the database.

### 2.4 Recap & Progress Module
- **Responsibilities:**
  - Generate `ConversationRecap` cards when a session completes (`FR-17`–`FR-19`, `BR-07`): selected improvements, at least one positive observation, and a suggested next focus.
  - Handle learner flags on `CoachingMoment` and `ConversationRecap` items (`FR-16`, `FR-20`).
  - Compute and update `ProgressAggregate` (`activityMeasures`, `recurringPatternSummary`, `strengthSummary`, `suggestedFocus`) (`FR-21`, `FR-24`).
  - Contextualize trends with speaking activity so more practice is not framed as worse performance (`FR-22`).
- **Boundaries:** Reads `ConversationSession` and `CoachingMoment` records; owns `ConversationRecap` and `ProgressAggregate` persistence.

## 3. Role of AI / Voice Components

The AI / Voice Layer is abstracted behind a `VoiceConversationProvider` boundary so that turn-based (STT → LLM → TTS) or continuous real-time voice APIs can be swapped without changing core business logic.

- **Conversational Partner:** Generates natural, context-aware replies to the learner's meaning.
- **Coaching Evaluator:** Evaluates the learner's utterance alongside proficiency level, feedback preference, and confidence/uncertainty signals to decide whether to surface a brief, polite `CoachingMoment`.
- **Recap Summarizer:** Produces concise, level-appropriate recap cards from the session's in-memory context and recorded `CoachingMoment` items.

## 4. Data & Privacy Boundaries

- **Persisted Entities (SRS Section 8):** `Learner`, `ConversationSession`, `CoachingMoment`, `ConversationRecap`, `ProgressAggregate`.
- **Ephemeral Artifacts (`NFR-06`, `NFR-07`):** Raw audio and full conversation transcripts are processed in-memory during the active session and discarded once the session ends and `ConversationRecap` is generated.
- **Observability (`NFR-08`):** System metrics (interaction failures, response latency, feedback display rates, and unhelpful-feedback flag rates) are recorded without storing raw conversational content.

## 5. Component Structure & Ownership Assignments

| Component | Scope | Owner | Phase 3 Contract |
| --- | --- | --- | --- |
| **Mobile-First Client** | Conversation UI, Recap Cards, Dashboard, Profile UI | *TBD* | `docs/contracts/client.md` |
| **Session & Profile Module** | `Learner`, topics/scenarios, `ConversationSession` lifecycle | *TBD* | `docs/contracts/session-profile.md` |
| **Live Conversation & Coaching Engine** | Voice orchestration, `VoiceConversationProvider`, Coaching Filter, `CoachingMoment` | *TBD* | `docs/contracts/conversation-coaching.md` |
| **Recap & Progress Module** | `ConversationRecap`, `ProgressAggregate`, feedback flagging | *TBD* | `docs/contracts/recap-progress.md` |
