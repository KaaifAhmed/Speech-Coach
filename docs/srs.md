# SpeechCoach Software Requirements Specification

**Version:** 0.1.2  
**Status:** Draft for Phase 1  
**Source:** `docs/discovery.md`  
**Product scope:** MVP

## 1. Purpose

SpeechCoach helps self-directed language learners improve spoken English without a human tutor. A learner records a response to a prompt, reviews the transcript the system heard, and receives focused, understandable feedback on what they said. The product prioritizes learning from real speech over fixed lesson sequences.

## 2. Problem Statement

Learners practicing alone often cannot identify grammar, vocabulary, or unnatural phrasing in their speech, and they lack timely explanations of how to improve. General speech-to-text can also silently normalize learner errors, which can make downstream feedback inaccurate. SpeechCoach must provide fast, limited, actionable feedback while allowing the learner to correct the transcript before it is analysed.

## 3. Product Goals

- Provide specific post-speech feedback based on a learner's own spoken response.
- Identify grammar, vocabulary, and naturalness improvements, including awkward but technically correct wording.
- Explain corrections clearly enough for learners to apply them later.
- Preserve learner control over the transcript used for analysis.
- Save session issues so recurring patterns can be identified in a future release.

## 4. Scope

### 4.1 MVP In Scope

- Mobile-first experience.
- English as the single target language.
- Prompted speaking tasks only.
- Audio recording and submission.
- Speech-to-text transcription with word-level timestamps and confidence where the selected provider supports them.
- Editable transcript confirmation before analysis.
- After-the-fact feedback for grammar, vocabulary, and naturalness.
- Per-issue correction, category, severity, and explanation.
- Per-session summary containing top issues, one positive observation, and a suggested next focus.
- Persistent storage of learner profiles, sessions, transcripts, issues, and issue history.

### 4.2 Out of Scope

- Detailed pronunciation assessment or phoneme-level scoring.
- Live conversation or real-time corrections during recording.
- Spaced-repetition drills.
- Support for multiple target or native languages per learner.
- Voice-based AI conversation partner.
- Forced alignment and read-aloud assessment.
- Dual-ASR recognition, unless needed after measuring transcription-error preservation.

## 5. Users and Assumptions

### 5.1 Primary User

A self-learner from beginner to upper-intermediate level who practices spoken English independently and wants feedback without booking a tutor.

### 5.2 Learner Profile

Each learner profile shall store one native language, English as the target language, and a proficiency level. The profile data shall be provided to the language-analysis service as context.

### 5.3 Operating Assumptions

- Learners complete prompted tasks rather than open-ended live conversations.
- Feedback is generated after the recording is submitted, not while the learner is speaking.
- The system can use a cloud automatic speech-recognition (ASR) provider and an LLM-based language-analysis service.
- A learner must be able to revise the ASR transcript before analysis because it may have changed what they actually said.

## 6. User Stories

| ID | Priority | User story | Acceptance outcome |
| --- | --- | --- | --- |
| US-01 | Must | As a learner, I want to set my native language and English level so feedback suits me. | A profile stores both fields and analysis receives them. |
| US-02 | Must | As a learner, I want to select a speaking prompt so I know what to respond to. | A prompted task is displayed before recording. |
| US-03 | Must | As a learner, I want to record and submit one or more spoken responses within a practice session. | Audio is captured and the response is added to a session. |
| US-04 | Must | As a learner, I want to see what the app heard and edit it before feedback is generated. | The transcript is presented as editable text; analysis uses the confirmed text. |
| US-05 | Must | As a learner, I want corrections with explanations so I understand how to improve. | Every displayed issue has original text, suggestion, category, severity, and explanation. |
| US-06 | Must | As a learner, I want a short, prioritized session summary so I know what to practice next. | The feedback screen shows up to three main issues, one strength, and one next focus. |
| US-07 | Should | As a learner, I want my past issues saved so recurring mistakes can be tracked. | Sessions and issues persist and can support recurring-pattern reporting. |
| US-08 | Should | As a learner, I want to mark a correction as inaccurate so bad feedback can be reviewed. | Each issue supports learner feedback indicating that the correction is wrong. |
| US-09 | Could | As a learner, I want to re-say a corrected sentence and get it re-checked. | A follow-up recording may be linked to an issue or session. |

## 7. Functional Requirements

### 7.1 Profile and Prompting

- **FR-01 (Must):** The system shall create and store a learner profile with native language, target language, and proficiency level.
- **FR-02 (Must):** For MVP, the target language shall be English.
- **FR-03 (Must):** The system shall present a speaking prompt before a learner records a response.

### 7.2 Recording and Transcription

- **FR-04 (Must):** The mobile client shall request microphone access before recording.
- **FR-05 (Must):** The learner shall be able to start, stop, discard, and submit a recording.
- **FR-06 (Must):** On submission, the system shall create a response within a practice session and send its audio to the ASR service. An MVP session may contain one response, but the model shall support a session containing multiple prompt-response turns or multiple responses to the same topic.
- **FR-07 (Must):** The transcription result shall include transcript text and retain word timestamps and confidence scores when available from the ASR provider.
- **FR-08 (Must):** The system shall identify low-confidence transcript words as uncertain input for language analysis; they shall not be treated as certain learner errors.

### 7.3 Transcript Confirmation

- **FR-09 (Must):** Before language analysis, the system shall show the learner the transcribed text in an editable form.
- **FR-10 (Must):** The learner shall be able to confirm the transcript without edits or revise it before continuing.
- **FR-11 (Must):** The language-analysis request shall use the learner-confirmed transcript as the primary text for feedback, while retaining the original ASR transcript and its uncertainty signals as supporting evidence.
- **FR-12 (Must):** The session shall retain both the original ASR transcript and the learner-confirmed transcript for quality evaluation.

### 7.4 Feedback Analysis and Display

- **FR-13 (Must):** The language-analysis service shall return structured issue data, not unstructured prose alone.
- **FR-14 (Must):** The MVP shall analyse grammar, vocabulary, and naturalness.
- **FR-15 (Must):** Each issue shall include: original wording, suggested wording, category, severity, and a one- or two-sentence explanation.
- **FR-16 (Should):** An issue may include a similar example sentence.
- **FR-17 (Must):** Each issue shall include a priority or severity assessment so feedback can be ordered by learner impact. The assessment scheme, labels, and thresholds shall be configurable and decided during solution design.
- **FR-18 (Must):** The feedback view shall prioritize higher-impact issues and limit displayed corrections per session to avoid overwhelming the learner. The presentation format, ordering rules, and exact MVP cap shall be configurable.
- **FR-19 (Must):** The system shall distinguish a correction from a naturalness suggestion so correct but awkward phrasing is not presented as an error.
- **FR-20 (Must):** The system shall present a concise session summary that highlights priority improvements, a positive observation, and a suggested focus for the next session. The exact summary structure and number of items shall be configurable.
- **FR-21 (Should):** A learner shall be able to report an individual correction as inaccurate.

### 7.5 Session History and Progress Data

- **FR-22 (Must):** The system shall persist each practice session, its response turns, prompts/topics, ASR transcripts, learner-confirmed transcripts, and feedback results. Retention of an audio reference shall be configurable and selected after evaluating storage cost, privacy, diagnostic value, and learner benefit.
- **FR-23 (Must):** The system shall persist each issue with its associated response turn, category, priority/severity assessment, original wording, suggestion, and explanation.
- **FR-24 (Should):** The system shall maintain aggregate issue counts by category and recurring pattern to support progress views.
- **FR-25 (Could):** The learner shall be able to record a retry for a corrected sentence and receive a new analysis.

## 8. Data Requirements

| Entity | Required fields |
| --- | --- |
| Learner | id, nativeLanguage, targetLanguage, proficiencyLevel, createdAt |
| Prompt | id, text, topic, active |
| PracticeSession | id, learnerId, topic, startedAt, completedAt, status |
| ResponseTurn | id, sessionId, promptId, sequenceNumber, recordedAt, audioReference (optional), asrTranscript, confirmedTranscript, status |
| TranscriptToken | responseTurnId, tokenText, startTime, endTime, confidence, isUncertain |
| Issue | id, responseTurnId, category, priorityAssessment, originalText, suggestedText, explanation, exampleSentence, feedbackStatus |
| SessionSummary | sessionId, priorityIssueIds, positiveObservation, nextFocus |
| ProgressAggregate | learnerId, category, patternKey (TBD), issueCount, lastSeenAt |

`ProgressAggregate` is a derived learner-history summary, not a separate piece of feedback. It supports questions such as “does this learner repeatedly have article errors?” `patternKey` is a future, stable identifier for a recurring error pattern; its definition is intentionally deferred until the progress-design work. Audio references are optional; the implementation and retention decision are deferred to solution design.

## 9. Non-Functional Requirements

- **NFR-01 Performance:** Feedback should be available within a few seconds after a learner confirms the transcript; the Phase 2 design shall set a measurable target and error budget.
- **NFR-02 Usability:** The recording, confirmation, and feedback flow shall be usable on a mobile-sized screen without requiring desktop interaction.
- **NFR-03 Clarity:** Feedback explanations shall use language appropriate to the learner's stated proficiency level.
- **NFR-04 Reliability:** A failed transcription or analysis request shall show a recoverable error state and preserve the recording/session when possible.
- **NFR-05 Data integrity:** Confirmed transcripts and their associated feedback must remain associated with the correct session and learner.
- **NFR-06 Privacy:** Audio, transcripts, learner profiles, and feedback history shall be accessible only to the associated learner and authorized system services.
- **NFR-07 Observability:** The system shall record transcription and analysis failures, latency, and learner reports of inaccurate corrections.

## 10. Business Rules

- BR-01: A response turn cannot enter language analysis until its transcript is confirmed by the learner.
- BR-02: Pronunciation and fluency may be captured as future categories but shall not generate MVP feedback.
- BR-03: Low ASR confidence is an uncertainty signal, not proof of a speech or grammar error.
- BR-04: Feedback must prioritize high-impact issues before minor polish.
- BR-05: The system must preserve a learner's confirmed wording even if it differs from the ASR result.
- BR-06: Learner transcript edits are important evidence, but are not automatically accepted as proof that the learner’s language use is correct. When the edit, ASR output, and feedback materially conflict, the system shall retain the evidence and may express uncertainty or request clarification rather than suppressing valid feedback.

## 11. Transcription-Error Mitigation Requirements

The MVP shall treat error preservation as a product-quality concern because ASR can silently correct learner speech.

- **TR-01:** Before selecting or finalizing the ASR provider, evaluate it with 50–100 recordings containing deliberate learner-like errors across several accents.
- **TR-02:** Measure the proportion of deliberate errors preserved in the output transcript and use the result to compare ASR options.
- **TR-03:** Configure ASR conservatively where supported: no grammar-oriented prompt, no previous-text conditioning, and deterministic/low-temperature transcription for Whisper-like providers.
- **TR-04:** Prefer a provider's verbatim transcription mode where one is available.
- **TR-05:** Pass low-confidence words to analysis as uncertain context.
- **TR-06:** The editable transcript confirmation step is mandatory for every analysed MVP session.
- **TR-07:** If preservation performance is inadequate, Phase 2 shall assess dual recognition using a language-model-heavy ASR and an acoustic-first model; this is not an MVP commitment.

## 12. Success Metrics

| Metric | Definition |
| --- | --- |
| Recurring-error reduction | Change over time in issue counts for a learner's repeated error patterns. |
| Repeat usage | Sessions completed per active learner per week. |
| Feedback helpfulness | Learner rating of correction usefulness. |
| Correction accuracy concern rate | Share of displayed corrections learners report as inaccurate. |
| Error-preservation rate | Share of deliberate test errors retained in the ASR transcript. |
| Feedback latency | Time from transcript confirmation to feedback display. |

Targets and instrumentation details shall be agreed during solution design.

## 13. Dependencies and Constraints

- A mobile client with microphone support is required.
- The project depends on an ASR service capable of returning a transcript; timestamps and confidences are preferred.
- The project depends on an LLM or equivalent language-analysis service that can reliably return schema-conformant structured output.
- The exact technology stack, API providers, authentication method, audio retention policy, and feedback cap are intentionally deferred to Phase 2.

## 14. Risks and Open Decisions

| Item | Impact | Planned response |
| --- | --- | --- |
| ASR silently normalizes learner errors | Feedback may analyse words the learner did not say. | Mandatory transcript confirmation, preservation evaluation, confidence handling. |
| Over-correction | Learners may feel overwhelmed. | Severity ordering and configurable cap. |
| Incorrect LLM feedback | Learners may receive misleading guidance. | Structured responses, learner reporting, quality monitoring. |
| Slow response time | The feedback loop feels broken. | Establish latency target and instrument service timings. |
| Exact error-pattern definition is undecided | Progress tracking may be inconsistent. | Define pattern keys and aggregation logic in component design. |
| Data retention and deletion rules are undecided | Privacy/compliance implementation cannot be finalized. | Decide policy during solution design before production storage. |

## 15. MVP Acceptance Criteria

The MVP is ready for integration testing when a learner can complete this end-to-end flow on a mobile client:

1. Create or use a profile configured for English learning.
2. View a speaking prompt and record a response.
3. Submit audio and receive an editable transcript.
4. Confirm or correct the transcript.
5. Receive limited, severity-prioritized grammar, vocabulary, and naturalness feedback with explanations.
6. View a summary with priority issues, a strength, and a next focus.
7. Have the session and issues stored for later progress analysis.

The system must also handle transcription or analysis failure with a recoverable user-facing state and must retain the confirmed transcript used for any completed feedback.

## Concerns (self):
- Should we use an ASR service for transcription and then send the transcription to LLM, or should we use a multi-modal LLM and send the recording to it directly?
- Would the learner correct their mistakes while reviewing the transcript themselves?
- Should we use a general purpose LLM for analysis, or something specific for this purpose (grammar/vocabular/naturalness)?
- How do we balance between ASR-corrected transcription (user said something wrong, ASR correct itself) and incorrect transcription (user said correctly, ASR transcribed incorrectly due to our settings)

