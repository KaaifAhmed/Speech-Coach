# SpeechCoach Solution Architecture (Monolith)

**Version:** 0.4  
**Status:** Phase 2 — Solution Design (Refined Modules & Diagrammatic Flows)  
**Source:** [docs/srs.md](srs.md)  

## 1. Architectural Overview

SpeechCoach uses a **modular client-server monolith architecture** with a **Flutter** mobile client, a **single modular backend server** split into **two high-cohesion, low-coupling modules** (**Profile Module** and **Conversation Module**), and an **infrastructure/provider layer** for SQL persistence and dual-mode AI/Voice (supporting both online Cloud AI APIs and local/self-hosted models such as Gemma 4).

```text
┌──────────────────────────────────────────────────────────────────┐
│                      Flutter Mobile Client                       │
│     Profile & Dashboard UI    │    Live Conversation & Recap UI  │
└──────────────┬──────────────────────────────────┬────────────────┘
               │ REST / JSON                      │ WebSocket + REST
               ▼                                  ▼
┌──────────────────────────────────────────────────────────────────┐
│                     Backend Monolith Server                      │
│                                                                  │
│  1. Profile Module                                               │
│     - Learner profile (name, nativeLanguage, level,              │
│       interests, feedbackPreference) (FR-01–02)                  │
│     - ProgressAggregate & Dashboard history (FR-21–24)           │
│     - Feedback flagging (FR-16, FR-20)                           │
│                          ▲                                       │
│                          │ (Session-end summary update)          │
│                          │                                       │
│  2. Conversation Module                                          │
│     - Topic/scenario selection & session lifecycle (FR-03–04)    │
│     - Live voice orchestration & Coaching Filter (FR-05–15)      │
│     - Post-session ConversationRecap generation (FR-17–19)       │
└──────────────┬──────────────────────────────────┬────────────────┘
               │                                  │
               ▼                                  ▼
┌──────────────────────────────┐   ┌───────────────────────────────┐
│   SQL Database (Infra)       │   │  AI / Voice Providers (Infra) │
│  - Learner                   │   │  (Called by Conversation      │
│  - ProgressAggregate         │   │   Module via                  │
│  - ConversationSession       │   │   VoiceConversationProvider)  │
│  - CoachingMoment            │   │  - Cloud AI APIs              │
│  - ConversationRecap         │   │  - Local Models (e.g. Gemma 4)│
└──────────────────────────────┘   └───────────────────────────────┘
```

## 2. Technology Stack

| Layer | Technology Choice | Rationale |
| --- | --- | --- |
| **Mobile Client** | **Flutter** (iOS & Android) | Single codebase, strong audio/mic plugin ecosystem, responsive mobile-first UI (`NFR-02`). |
| **Backend Server** | **Modular Monolith Web Server** | Keeps both backend modules in one deployable unit for fast MVP iteration. |
| **API & Transport** | **REST (JSON) + WebSockets** | REST/JSON for profile, topics, recap, and dashboard; WebSockets for low-latency live audio streaming and in-conversation coaching. |
| **Database** | **SQL / Relational DB** (e.g., PostgreSQL / SQLite) | Relational structure fits the 5 SRS entities and simplifies `ProgressAggregate` queries. |
| **AI / Voice Providers** | **Dual-Mode** (Cloud AI APIs + Local Models like Gemma 4) | `VoiceConversationProvider` adapter lets the Conversation Module run against online APIs or local/self-hosted models without changing core logic. |

## 3. Module Responsibilities & Boundaries

### 3.1 Flutter Mobile Client
- **Responsibilities:**
  - **Main Home = Conversation Page:** Opens directly to the live conversation view with an **animated AI avatar** (synchronized to conversational activity) that greets and hooks the learner immediately.
  - **Voice & Real-Time Transcripts:** Microphone capture, **spoken AI audio playback (TTS)** synced with avatar animation, and a **small real-time transcription box** at the bottom.
  - **Hamburger Sidebar:** Top-left hamburger menu opening a sidebar with previous conversations and high-level analytics/progress.
  - Profile onboarding (`name`, `nativeLanguage`, `proficiencyLevel`, `interests`, `feedbackPreference`, and **AI avatar selection**), non-intrusive coaching display (`FR-07`, `BR-03`), and recap cards (`FR-17`–`FR-20`).
  - Recoverable error states on network/WebSocket failure (`FR-08`, `NFR-05`).

### 3.2 Profile Module
- **Responsibilities:**
  - Owns `Learner` profile (`id`, `name`, `nativeLanguage`, `targetLanguage = "en"`, `proficiencyLevel`, `interests`, `feedbackPreference`, `createdAt`).
  - Owns `ProgressAggregate` (`activityMeasures`, `recurringPatternSummary`, `strengthSummary`, `suggestedFocus`) and contextualizes trends with speaking activity (`FR-21`–`FR-24`).
  - Records learner flags on unhelpful/inaccurate coaching or recap items (`FR-16`, `FR-20`).
- **Boundaries:** Exposes learner context (`name`, `proficiencyLevel`, `interests`, `feedbackPreference`) to the Conversation Module, and receives session-completion summaries from the Conversation Module to update `ProgressAggregate`.

### 3.3 Conversation Module
- **Responsibilities:**
  - Owns the full conversation lifecycle: starting (`ConversationSession`, topic/scenario selection), performing (live multi-turn voice interaction + Coaching Filter + `CoachingMoment`), and ending (`ConversationRecap` generation) (`FR-03`–`FR-19`, `BR-01`–`BR-07`).
  - Calls the `VoiceConversationProvider` infrastructure adapter for STT, LLM, and TTS.
  - Notifies the Profile Module on session completion to update `ProgressAggregate`.
- **Boundaries:** Keeps raw audio and full transcripts **in-memory only**; discards them once `ConversationRecap` is generated (`NFR-07`).

## 4. System Flows & Component Interactions

### Flow 1: Profile Setup & Dashboard

```mermaid
sequenceDiagram
    participant C as Flutter Client
    participant P as Profile Module
    participant DB as SQL Database

    C->>P: createProfile(name, nativeLanguage, level, interests, preference)
    P->>DB: Insert Learner & initial ProgressAggregate
    DB-->>P: Saved Learner
    P-->>C: Profile created (Learner)

    C->>P: getDashboard(learnerId)
    P->>DB: Query ProgressAggregate & recent session topics
    DB-->>P: Dashboard data
    P-->>C: ProgressDashboard
```

### Flow 2: Live Conversation & Coaching

```mermaid
sequenceDiagram
    participant C as Flutter Client
    participant Conv as Conversation Module
    participant P as Profile Module
    participant AI as AI / Voice Provider
    participant DB as SQL Database

    C->>Conv: startSession(learnerId, topicOrScenario)
    Conv->>P: getLearnerContext(learnerId)
    P-->>Conv: Learner context (name, level, interests, preference)
    Conv->>DB: Insert ConversationSession (status="active")
    Conv-->>C: Session started (sessionId)

    loop Each Conversational Turn
        C->>Conv: sendAudioTurn(audioChunk, turnEnd)
        Conv->>AI: transcribe(audio) -> text, sttConfidence
        Conv->>AI: generateReplyAndCoaching(history, learnerContext, text)
        AI-->>Conv: replyText + candidateCoaching
        Conv->>AI: synthesizeSpeech(replyText) -> audioBytes
        Conv-->>C: deliverResponse(replyText, audioBytes)
        Note over Conv: Coaching Filter checks uncertainty, level & preference
        opt Passed Coaching Filter
            Conv->>DB: Insert CoachingMoment
            Conv-->>C: deliverCoaching(coachingMoment)
        end
    end
```

### Flow 3: Session End, Recap & Progress Update

```mermaid
sequenceDiagram
    participant C as Flutter Client
    participant Conv as Conversation Module
    participant P as Profile Module
    participant DB as SQL Database

    C->>Conv: endSession(sessionId)
    Conv->>DB: Update ConversationSession (status="completed", duration)
    Conv->>Conv: generateRecap(inMemoryContext, coachingMoments)
    Conv->>DB: Insert ConversationRecap
    Note over Conv: Discard in-memory raw audio & full transcript (NFR-07)
    Conv->>P: updateProgress(learnerId, duration, coachingMoments)
    P->>DB: Update ProgressAggregate
    Conv-->>C: ConversationRecap
```

## 5. Component Structure (Ready for Phase 3 Contracts)

| Component | Scope | Phase 3 Contract |
| --- | --- | --- |
| **Flutter Mobile Client** | Profile/Dashboard UI, Conversation UI, Recap Cards | `docs/contracts/client.md` |
| **Profile Module** | `Learner` (`name`, `interests`, level, preference), `ProgressAggregate`, feedback flags | `docs/contracts/profile.md` |
| **Conversation Module** | `ConversationSession`, `VoiceConversationProvider` (Cloud + Local), Coaching Filter, `CoachingMoment`, `ConversationRecap` | `docs/contracts/conversation.md` |
