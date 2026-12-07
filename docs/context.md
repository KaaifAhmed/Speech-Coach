# SpeechCoach — Project Context & Progress

> **About this document:** This is a concise, token-efficient context brief for AI assistants and developers joining the project. It summarizes current SDLC progress, core architectural decisions, and critical constraints, with links to detailed specs. Read this first before diving into individual documents.

## Current Progress
- **Phase 1 (Discovery & SRS):** Complete ([docs/discovery.md](discovery.md), [docs/srs.md](srs.md)).
- **Phase 2 (Solution Design):** Complete ([docs/architecture-monolith.md](architecture-monolith.md)). *(Note: [docs/architecture-on-device.md](architecture-on-device.md) is an alternative BYOC/on-device design; **Monolith** is the active MVP target.)*
- **Phase 3 (Component Design):** Complete ([docs/contracts/client.md](contracts/client.md), [docs/contracts/profile.md](contracts/profile.md), [docs/contracts/conversation.md](contracts/conversation.md)).
- **Phase 4 (Implementation — In Progress):**
  - **Backend Stack:** FastAPI + SQLAlchemy + SQLite (`backend/`).
  - **Conversation Module:** Complete (models, `VoiceConversationProvider` with `MockVoiceProvider` & LangChain-backed `CloudVoiceProvider`, Coaching Filter, ephemeral session manager, REST + WebSocket endpoints).
  - **Profile Module:** Complete (`Learner`, `ProgressAggregate`, `POST /api/learners`, `GET/PATCH /api/profile`, `GET /api/dashboard`, `POST /api/feedback-flags`, and Conversation boundary).
  - **Tests & Tooling:** 8 passing `pytest` tests (`backend/tests/`) and `backend/test_client.html`.
  - **Next:** **Flutter Mobile Client** implementation ([docs/contracts/client.md](contracts/client.md)).

## High-Level Architecture & Stack (Active MVP)
- **Client:** **Flutter** mobile app (iOS & Android), communicating via **REST (JSON)** and **WebSockets**.
- **Backend:** **Modular Monolith Web Server** with two high-cohesion modules:
  1. **Profile Module:** `Learner` (`name`, `nativeLanguage`, `targetLanguage="en"`, `proficiencyLevel`, `interests`, `feedbackPreference`), `ProgressAggregate` / dashboard, and feedback flagging.
  2. **Conversation Module:** `ConversationSession` lifecycle (start, live turns, end), `VoiceConversationProvider`, Coaching Filter, `CoachingMoment`, and `ConversationRecap`.
- **Database:** **SQL / Relational DB** storing only the 5 derived entities above.
- **AI / Voice:** Dual-mode `VoiceConversationProvider` supporting both **Cloud AI APIs** and **Local Models** (model-agnostic).
- **Auth:** All user-level REST & WebSocket endpoints require `Authorization: Bearer <JWT>` (`learnerId` derived from token).

## Critical Rules & Design Decisions
- **Meaning-First & No Interruption (`BR-01`–`BR-03`):** AI responds to meaning first; coaching is never shown while the learner is actively speaking (client queues until `turn_end`).
- **Coaching Filter (`FR-10`–`FR-15`):** Suppresses uncertain corrections (`sttConfidence < 0.70` or `candidateCoaching.confidence < 0.75`), respects `feedbackPreference` (`minimal` / `balanced` / `detailed`), and distinguishes corrections from naturalness suggestions.
- **Ephemeral Audio & Transcripts (`NFR-07`):** Raw audio and full transcripts are **never** persisted to the DB. Client holds active-session turn text in-memory/ephemeral state for `resync_context` on WebSocket reconnect, then discards it after `ConversationRecap` is generated.
