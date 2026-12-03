# SpeechCoach Solution Architecture

**Version:** 0.2  
**Status:** Phase 2 — Solution Design (Finalized Stack)  
**Source:** [docs/srs.md](srs.md)  

## 1. Architectural Overview

SpeechCoach uses a **fully-mobile, local-first, BYOC (Bring Your Own Cloud)** architecture built with **Flutter**, paired with a **minimal serverless token-broker** for secure Cloud AI access. There is no application backend server or central user database to maintain.

```text
┌──────────────────────────────────────────────────────────┐
│                 Flutter Mobile Application               │
│                                                          │
│  1. Application Layer (UI / Presentation)                │
│     - Google Sign-In & Drive appDataFolder authorization │
│     - Live Conversation UI (mic/audio, non-intrusive     │
│       coaching display, recoverable error states)        │
│     - Recap Cards, Dashboard & Profile UI                │
│                                                          │
│  2. Logic Layer (Domain & Orchestration)                 │
│     - Session & Profile Manager (FR-01–04)               │
│     - Live Conversation & Coaching Engine (FR-05–16)     │
│       * Meaning-first, no-interruption (BR-01–03)        │
│       * Level-aware, uncertainty-aware Coaching Filter   │
│     - Recap & Progress Engine (FR-17–24)                 │
│                                                          │
│  3. AI Layer (Provider-agnostic VoiceConversationProvider)│
│     - Cloud AI orchestration (STT / LLM / TTS or         │
│       Realtime Voice) using short-lived session tokens   │
│                                                          │
│  4. Data Layer (Local SQLite + BYOC Sync)                │
│     - Local SQLite DB (5 derived entities, offline-first)│
│     - Spaced Google Drive Sync Adapter (appDataFolder)   │
└──────────────┬───────────────────────────┬───────────────┘
               │                           │
               │ (1) Google ID Token       │ (3) Spaced Backup/Sync
               ▼                           ▼
┌────────────────────────────┐   ┌─────────────────────────┐
│  Serverless Token-Broker   │   │   User's Google Drive   │
│  (e.g. Cloudflare Worker)  │   │  (appDataFolder /       │
│  - Verifies Google Token   │   │   encrypted snapshot)   │
│  - Issues short-lived AI   │   └─────────────────────────┘
│    session token           │
└──────────────┬─────────────┘
               │ (2) Direct Client-to-AI
               ▼
┌────────────────────────────┐
│       Cloud AI API         │
│  (STT / LLM / TTS / Voice) │
└────────────────────────────┘
```

## 2. Technology Stack

| Layer | Technology Choice | Rationale |
| --- | --- | --- |
| **Mobile Framework** | **Flutter** (iOS & Android) | Single codebase, strong audio/mic plugin ecosystem, responsive mobile-first UI (`NFR-02`). |
| **Local Persistence** | **SQLite** (e.g. `sqflite` or `drift`) | Relational structure fits the 5 SRS entities and simplifies `ProgressAggregate` queries. |
| **Cloud Backup (BYOC)** | **Google Drive `appDataFolder`** | Zero backend DB cost; user owns their data; hidden from user's main Drive UI (`NFR-06`). |
| **AI Inference** | **Cloud AI API** | High-quality, low-latency STT, level-aware ESL coaching, and natural TTS without heavy on-device models. |
| **AI Auth** | **Serverless Token-Broker** | Single stateless function (e.g., Cloudflare Worker) exchanges a Google ID token for a short-lived AI token so API keys are never embedded in the app. |

## 3. Module Responsibilities & Requirements Mapping

### 3.1 Application Layer (Flutter UI)
- **Responsibilities:**
  - Google Sign-In onboarding and Drive `appDataFolder` permission flow.
  - Microphone capture, audio playback, and live conversation UI (`NFR-02`).
  - Profile setup and feedback-preference controls (`FR-01`, `FR-14`).
  - Topic/scenario selection or suggestion (`FR-03`).
  - Non-intrusive display of in-conversation coaching and unhelpful-feedback reporting (`FR-07`, `FR-10`, `FR-16`).
  - Post-conversation recap cards (`FR-17`–`FR-20`) and progress dashboard (`FR-21`–`FR-23`).
  - Recoverable error states when live interaction or network fails (`FR-08`, `NFR-05`).
- **Boundaries:** Communicates only with the Logic Layer; has no direct access to SQLite, Drive APIs, or Cloud AI endpoints.

### 3.2 Logic Layer (Domain & Orchestration)
- **Session & Profile Manager (`FR-01`–`FR-04`):**
  - Manages `Learner` profiles (`nativeLanguage`, `targetLanguage = "en"`, `proficiencyLevel`, `feedbackPreference`).
  - Provides curated/suggested topics and manages `ConversationSession` lifecycle (`active`, `completed`, `interrupted`/`failed`).
- **Live Conversation & Coaching Engine (`FR-05`–`FR-16`):**
  - Orchestrates multi-turn voice interaction via the AI Layer.
  - Enforces **meaning-first** responses (`BR-02`) and **no-interruption** while the learner is speaking (`FR-07`, `BR-03`).
  - Applies the **Coaching Filter** (`FR-10`–`FR-15`, `BR-04`–`BR-06`): selects high-value, level-appropriate issues (`grammar`, `vocabulary`, `naturalness`, `communication_clarity`), distinguishes corrections from naturalness suggestions, suppresses confident corrections when confidence is low, and respects `feedbackPreference`.
  - Emits `CoachingMoment` records.
- **Recap & Progress Engine (`FR-17`–`FR-24`):**
  - Generates `ConversationRecap` cards on session completion (`BR-07`).
  - Handles learner flags on `CoachingMoment` and `ConversationRecap` items (`FR-16`, `FR-20`).
  - Computes `ProgressAggregate` (`activityMeasures`, `recurringPatternSummary`, `strengthSummary`, `suggestedFocus`) and contextualizes trends with speaking activity (`FR-22`).

### 3.3 AI Layer & Serverless Token-Broker
- **Provider-agnostic `VoiceConversationProvider`:** Abstracts STT, LLM, and TTS (or Realtime Voice) so providers can be swapped without changing the Logic Layer.
- **Serverless Token-Broker:** Stateless endpoint that verifies the learner's Google Sign-In ID token and returns a short-lived, scoped AI session token.
- **Roles:** Conversational Partner (meaning-first replies), Coaching Evaluator (level- and confidence-aware guidance), and Recap Summarizer.

### 3.4 Data Layer (SQLite + Google Drive `appDataFolder`)
- **Local SQLite Store:** Owns persistence of the 5 derived entities (`Learner`, `ConversationSession`, `CoachingMoment`, `ConversationRecap`, `ProgressAggregate`) for fast, offline-first access.
- **Spaced Google Drive Sync:** Periodically (e.g., on session completion, app launch, or manual trigger) syncs a versioned snapshot to the user's Google Drive `appDataFolder` to support device backup/restore.

## 4. Data & Privacy Boundaries

- **Persisted Entities (SRS Section 8):** `Learner`, `ConversationSession`, `CoachingMoment`, `ConversationRecap`, `ProgressAggregate`.
- **Ephemeral Artifacts (`NFR-06`, `NFR-07`):** Raw audio and full conversation transcripts are processed in-memory during the active session and discarded once the session ends and `ConversationRecap` is generated. They are never written to SQLite or Google Drive.
- **Observability (`NFR-08`):** Interaction failures, response latency, feedback display rates, and unhelpful-feedback flag rates are tracked without storing raw conversational content.
