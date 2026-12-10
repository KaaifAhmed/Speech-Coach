# SpeechCoach Software Requirements Specification

**Version:** 0.2
**Status:** Draft for Phase 1  
**Source:** `docs/discovery.md`  
**Product scope:** Conversational MVP

## 1. Purpose

SpeechCoach enables self-directed learners to practise spoken English through live voice conversations with an AI partner. The AI responds to the learner's meaning and, when useful, gives brief, polite, level-appropriate language guidance without disrupting the conversation. Afterward, recap cards and a progress dashboard help learners reflect on their development.

This specification defines product behaviour and deliberately does not prescribe a particular AI vendor, model, speech-processing pipeline, transcript format, or voice-interaction protocol.

## 2. Problem Statement

Learners often lack an available, low-pressure partner for meaningful spoken-English practice. Feedback received after an isolated recording can feel detached from the moment where learning happened, while constant corrections make speaking stressful. SpeechCoach must combine natural conversation with selective, supportive feedback and make longer-term progress visible without assuming that raw conversation content is retained.

## 3. Product Goals

- Enable regular spoken-English conversation practice without a human tutor.
- Keep the conversation primary; coaching must be brief, supportive, and secondary to communication.
- Tailor feedback to the learner's proficiency level and focus on high-value improvements.
- Provide required end-of-conversation recap cards.
- Provide a dashboard that makes activity, strengths, and recurring improvement opportunities understandable over time.
- Remain implementation-agnostic so a suitable real-time AI capability can be selected during solution design.

## 4. Scope

### 4.1 MVP In Scope

- Mobile-first live voice conversations in English, opening directly on the **Conversation Page** as the main home screen.
- An **interactive, selectable AI avatar** with animated visual states synchronized to conversational activity, paired with **spoken AI audio** (TTS).
- Immediate AI avatar greeting and conversational hook on launch/login to get the learner talking right away (replacing manual topic/scenario selection).
- A **real-time transcription box** at the bottom of the conversation screen showing live user and AI speech.
- A **top-left hamburger sidebar** containing previous conversations and high-level analytics/progress.
- AI responses that address the learner's intended meaning and continue the conversation.
- Light, selective, in-conversation feedback for grammar, vocabulary, naturalness, and communication clarity.
- Level-dependent feedback: beginner learners receive foundational, high-impact guidance; more advanced learners may receive nuanced vocabulary, style, and naturalness suggestions.
- A learner-controlled feedback preference, including at least feedback frequency/directness.
- Required post-conversation recap cards.
- A dashboard showing speaking activity, recurring patterns, strengths, and a suggested next focus.
- Storage of the derived information needed for recap cards and dashboard progress.

### 4.2 Out of Scope

- Detailed pronunciation, phoneme-level, or numerical fluency scoring.
- Formal spaced-repetition drills.
- Multiple target languages.
- A mandated method for retaining raw audio, transcripts, or full conversation text.
- A mandated speech-recognition, language-model, or real-time communication provider.
- Fixed feedback-category labels, severity values, summary-card formats, or interaction transport.

## 5. Users and Assumptions

### 5.1 Primary User

A beginner to upper-intermediate self-learner who wants conversational English practice without scheduling time with a tutor.

### 5.2 Learner Profile

Each learner profile shall store one native language, English as the target language, and a proficiency level. It shall also store the learner's feedback preference. This information shall guide the conversation and feedback experience.

### 5.3 Operating Assumptions

- A conversation session may contain multiple exchanges and may be based on a topic, scenario, or open conversational goal.
- The product may use turn-based or more continuous voice interaction; the implementation decision is deferred.
- The system may use raw speech, derived text, or other signals internally, but no particular processing approach is a product requirement.
- Raw audio and full transcripts are not assumed to be retained. Their retention, summarization, and deletion policy must be decided before production storage is implemented.

## 6. User Stories

| ID | Priority | User story | Acceptance outcome |
| --- | --- | --- | --- |
| US-01 | Must | As a learner, I want to set my native language, English level, and feedback preference so practice suits me. | The profile stores these choices and they affect feedback behaviour. |
| US-02 | Must | As a learner, I want to choose or receive a topic or scenario so I can begin a relevant conversation. | A conversation can start with a topic, scenario, or open goal. |
| US-03 | Must | As a learner, I want to speak naturally with an AI partner so I can practise real conversation. | The AI responds to the learner's meaning and continues the exchange. |
| US-04 | Must | As a learner, I want gentle feedback during a conversation so I can improve without losing the flow. | The system displays selected brief guidance without interrupting speech. |
| US-05 | Must | As a learner, I want feedback suitable for my level so I am not distracted by concepts beyond my current ability. | Feedback selection and wording reflect the learner's proficiency level. |
| US-06 | Must | As a learner, I want recap cards after a conversation so I know what went well and what to practise next. | A completed conversation shows selected improvements, a strength, and a next focus. |
| US-07 | Must | As a learner, I want a dashboard so I can understand my activity and progress over time. | The dashboard displays activity, recurring patterns, strengths, and a suggested focus. |
| US-08 | Should | As a learner, I want to control how often and how directly I am corrected. | The learner can change feedback preference for future conversations. |
| US-09 | Should | As a learner, I want to flag feedback that was unhelpful or inaccurate. | A recap or coaching item can be marked as unhelpful or inaccurate. |

## 7. Functional Requirements

### 7.1 Profile and Conversation Setup

- **FR-01 (Must):** The system shall create and store a learner profile with native language, target language, proficiency level, and feedback preference.
- **FR-02 (Must):** For MVP, the target language shall be English.
- **FR-03 (Must):** The main home screen shall be the Conversation Page, where a selectable, animated AI avatar greets and prompts the learner immediately to start speaking (no manual topic-selection step required).
- **FR-03a (Must):** The AI partner shall speak its responses aloud (TTS) synchronized with the avatar's animated visual state, and display a real-time transcription box at the bottom of the screen for both user and AI speech.
- **FR-03b (Must):** A top-left hamburger menu shall open a sidebar displaying previous conversations and high-level analytics.
- **FR-04 (Must):** The system shall start and end a conversation session and support multiple learner and AI exchanges within it.

### 7.2 Live Conversation

- **FR-05 (Must):** The system shall provide a live voice-conversation experience using an implementation approach selected during solution design.
- **FR-06 (Must):** The AI shall respond to the learner's intended meaning and continue the conversation with a relevant response or question.
- **FR-07 (Must):** The system shall not present coaching while the learner is actively speaking.
- **FR-08 (Must):** The system shall handle an unavailable or failed live interaction with a recoverable user-facing state.

### 7.3 In-Conversation Guidance

- **FR-10 (Must):** The system shall provide brief, polite, selective language guidance during a conversation when it is likely to help the learner.
- **FR-11 (Must):** The system shall prioritize communication-blocking, recurring, or level-appropriate high-value issues over minor polish.
- **FR-12 (Must):** The system shall adapt feedback selection, difficulty, and wording to the learner's proficiency level. 
- **FR-13 (Must):** The system shall distinguish a language correction from an optional naturalness suggestion.
- **FR-14 (Must):** The system shall use a configurable feedback-frequency/directness preference.
- **FR-15 (Must):** The system shall avoid a confident correction when its interpretation of the learner's speech or intent is insufficiently reliable.
- **FR-16 (Should):** The system shall allow a learner to report an in-conversation guidance item as unhelpful or inaccurate.

### 7.4 Conversation Recap

- **FR-17 (Must):** When a conversation ends, the system shall display recap cards containing selected improvements, at least one positive observation, and a suggested next focus.
- **FR-18 (Must):** Recap cards shall be based on the conversation and shall not repeat every issue encountered.
- **FR-19 (Must):** The recap-card structure, ordering, and amount of detail shall be configurable.
- **FR-20 (Could):** A learner shall be able to flag a recap item as unhelpful or inaccurate.

### 7.5 Dashboard and Progress

- **FR-21 (Must):** The system shall provide a dashboard with conversation activity, recurring language patterns, strengths, and a suggested area of focus.
- **FR-22 (Must):** Dashboard trends shall be presented with context so more detected issues are not automatically framed as poorer performance when the learner has spoken more.
- **FR-23 (Should):** The system shall show recent conversation topics or activity history without requiring retention of raw conversational content.
- **FR-24 (Must):** The system shall store the derived session and feedback information necessary to generate recap cards and dashboard trends.

## 8. Data Requirements

| Entity | Required fields |
| --- | --- |
| Learner | id, nativeLanguage, targetLanguage, proficiencyLevel, feedbackPreference, createdAt |
| ConversationSession | id, learnerId, topicOrScenario, startedAt, endedAt, duration, status |
| CoachingMoment | id, sessionId, feedbackArea, guidanceSummary, learnerLevelContext, shownAt, learnerFeedbackStatus |
| ConversationRecap | id, sessionId, selectedImprovementSummaries, positiveObservation, nextFocus |
| ProgressAggregate | learnerId, activityMeasures, recurringPatternSummary, strengthSummary, suggestedFocus, updatedAt |

`ProgressAggregate` is a derived learner-history summary used by the dashboard. It is not a raw event log or a separate correction. The exact implementation of recurring patterns is deferred to solution design.

Raw audio, full transcripts, and turn-level content are intentionally absent from this required model. If any are retained, Phase 2 must define their learner value, retention duration, access controls, deletion behaviour, privacy implications, and storage cost.

## 9. Non-Functional Requirements

- **NFR-01 Responsiveness:** The live interaction shall respond promptly enough to feel conversational. Phase 2 shall set measurable responsiveness targets suitable for the selected approach.
- **NFR-02 Usability:** The conversation, recap, and dashboard shall be usable on a mobile-sized screen.
- **NFR-03 Clarity:** In-conversation guidance and recap wording shall be understandable at the learner's stated proficiency level.
- **NFR-04 Conversation quality:** Feedback shall preserve conversational flow and avoid a tone that feels punitive, repetitive, or like a formal test.
- **NFR-05 Reliability:** A failed or interrupted interaction shall provide a recoverable state without falsely recording a completed session.
- **NFR-06 Privacy:** Derived learner data, recaps, and dashboard data shall be accessible only to the associated learner and authorized system services.
- **NFR-07 Data minimization:** Raw audio need not be retained; conversation transcripts and derived session data may be stored to support previous-conversation history and progress tracking.
- **NFR-08 Observability:** The system shall record interaction failures, responsiveness, feedback display rates, and learner reports of unhelpful feedback.

## 10. Business Rules

- BR-01: Conversation quality takes precedence over correcting every error.
- BR-02: The system must respond to meaning before or alongside any language guidance.
- BR-03: The system must not coach a learner while they are actively speaking.
- BR-04: Feedback must be level-dependent and preference-aware.
- BR-05: Uncertain interpretation must reduce the likelihood of confident correction.
- BR-06: A naturalness suggestion must not be presented as a factual error.
- BR-07: A completed conversation must produce recap cards, subject to recoverable failure handling.

## 11. Success Metrics

| Metric | Definition |
| --- | --- |
| Conversation Duration | Completed duration of live conversations per active learner per week. |
| Repeat usage | Learners returning for another conversation within a defined period. |
| Conversation quality | Learner rating of whether the interaction felt natural and useful. |
| Feedback helpfulness | Learner rating of in-conversation guidance and recap cards. |
| Feedback concern rate | Share of guidance or recap items learners mark as unhelpful or inaccurate. |
| Responsiveness | Time from learner completion to a meaningful AI response. |
| Pattern progress | Change in selected recurring patterns over time, interpreted alongside speaking activity. |

## 12. Dependencies and Open Decisions

- A mobile client with microphone and live-interaction support is required.
- The solution requires a real-time AI capability able to sustain a useful spoken conversation and provide context-aware guidance.
- The AI provider, model, speech/text processing method, and interaction transport are deliberately unselected.
- The product team must decide the raw-data retention policy before implementation of production storage.
- The product team must define initial learner feedback-preference options and the threshold for showing guidance during solution design.

## 13. Risks

| Item | Impact | Planned response |
| --- | --- | --- |
| Slow interaction | Conversation feels unnatural or fails. | Set and measure responsiveness targets during solution design. |
| Too much guidance | Learner loses confidence or conversational flow. | Level-aware selection, learner preference, and recap rather than exhaustive correction. |
| Incorrect interpretation or guidance | Learner receives misleading feedback. | Confidence-aware behaviour, learner reporting, and quality monitoring. |
| Misleading dashboard interpretation | Learner may think more practice means worse performance. | Contextualize trends with speaking activity and supportive wording. |
| Raw-data retention is unclear | Privacy, cost, and architecture cannot be finalized. | Define retention/deletion policy before production storage. |

## 14. MVP Acceptance Criteria

The MVP is ready for integration testing when a learner can:

1. Create or use an English-learning profile with a proficiency level and feedback preference.
2. Start a live voice conversation using a selected or suggested topic/scenario.
3. Exchange multiple conversational turns with an AI partner that responds to meaning.
4. Receive selective, polite, level-appropriate guidance without being interrupted while speaking.
5. End the conversation and receive recap cards with selected improvements, a strength, and a next focus.
6. View dashboard activity, recurring-pattern summaries, strengths, and a suggested focus.
7. Report an unhelpful or inaccurate guidance/recap item.

The system must show a recoverable state when live interaction fails and must not require raw-audio or transcript retention to deliver the MVP experience.
