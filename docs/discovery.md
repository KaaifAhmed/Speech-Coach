# SpeechCoach: Program Description

*Working draft v0.2*

## 1. Overview

SpeechCoach is a language-learning companion for spoken English practice. A learner holds a live voice conversation with an AI partner about a chosen topic or scenario. The partner responds naturally to the learner's meaning and lightly, politely mentions selected language improvements without breaking the flow. A separate dashboard helps the learner reflect on longer-term progress.

The product is defined by this learner experience, not by a prescribed AI provider, model, transcription method, or voice-interaction transport.

## 2. Goals

- Give learners regular, low-pressure opportunities to speak English in meaningful conversations.
- Keep the conversation natural while offering selective, supportive language feedback.
- Adapt feedback to the learner's proficiency level: focus on foundational, high-value issues for beginners and permit more nuanced vocabulary, style, and naturalness guidance for advanced learners.
- Avoid overwhelming the learner by skipping minor or uncertain issues.
- End each conversation with useful recap cards.
- Help learners understand patterns over time through a progress dashboard.

## 3. Target User

Self-learners from beginner to upper-intermediate level who want speaking practice without a human tutor. Version 1 assumes English as the target language and one native language and proficiency level per learner profile.

## 4. Core Flow

1. **Choose:** The learner starts a conversation and selects or receives a topic/scenario.
2. **Converse:** The learner speaks with the AI partner in a live voice interaction.
3. **Coach lightly:** The AI responds to the learner's meaning, and when useful, adds a brief, polite correction or suggestion before continuing the conversation.
4. **Recap:** At the end of the conversation, the learner sees summary cards covering key improvements, a strength, and a suggested next focus.
5. **Reflect:** The dashboard shows activity and longer-term patterns across conversations.

The product may use turn-based or more continuous voice interaction. That implementation decision is deliberately open; the learner experience must remain conversational in either case.

## 5. Feedback Areas

| Area | Purpose | Example |
| --- | --- | --- |
| Grammar | Help with meaningfully incorrect tense, agreement, articles, prepositions, or word order. | "Yesterday I go" → "Yesterday I went" |
| Vocabulary | Help with incorrect or unsuitable words. | A false friend or inaccurate word choice |
| Naturalness | Suggest a more idiomatic phrasing when appropriate for the learner's level. | A literal translation → a common English expression |
| Communication clarity | Clarify wording when it makes the intended meaning hard to understand. | Ambiguous phrasing → clearer phrasing |

Pronunciation and fluency can be considered later, but detailed scoring is not an MVP commitment.

## 6. Feedback Principles

- Reply to the learner's meaning first; feedback must not replace a natural response.
- Mention only feedback that is useful, sufficiently reliable, and appropriate to the learner's level.
- Keep in-conversation feedback brief and friendly; avoid formal error-card language during the conversation.
- Do not interrupt a learner while they are speaking.
- Do not correct every small issue. One useful observation is better than a list of corrections.
- Treat a language correction as distinct from an optional naturalness suggestion.
- If the system is uncertain about what the learner said, it should avoid presenting a confident correction.

## 7. Product Shape

- **Conversation view:** The primary interface, containing the live voice conversation and any brief in-context coaching.
- **Conversation recap:** Required end-of-conversation cards with selected improvements, a positive observation, and a next focus. The exact card design is changeable.
- **Dashboard:** A separate page with speaking activity, recurring patterns, strengths, and suggested areas of focus.
- **Learner profile:** Native language, target language, and proficiency level.

The implementation may use any suitable real-time AI capability. The documentation intentionally does not require a particular vendor, model type, speech-recognition service, or text-transcript workflow.

## 8. Data and Retention Direction

The product needs enough information to produce recap cards and dashboard trends. It must not assume that raw audio or full conversation transcripts are retained. Whether to retain, summarize, or immediately discard raw conversational artifacts is an open privacy, cost, and product decision for solution design.

Conceptual records:

- **Learner:** native language, target language, level, feedback preference
- **Conversation session:** date, topic/scenario, duration, status
- **Coaching moment:** selected improvement or suggestion shown during a session
- **Conversation recap:** end-of-session cards
- **Progress summary:** derived recurring patterns, strengths, activity, and suggested focus

## 9. MVP Scope

In:

- English speaking practice through live AI conversation
- Topic/scenario selection or suggestion
- Level-aware, light in-conversation coaching for grammar, vocabulary, naturalness, and communication clarity
- Required post-conversation recap cards
- Learner profile and feedback-preference controls
- Dashboard with conversation activity, recurring patterns, strengths, and suggested focus
- Provider- and transport-agnostic implementation

Out (later):

- Detailed pronunciation or phoneme-level scoring
- Formal drills and spaced repetition
- Multiple target languages
- A requirement to store raw audio or full transcripts
- Rigid correction-frequency rules, fixed severity labels, or fixed summary-card layouts

## 10. Key Risks and Open Questions

- **Conversation quality:** The AI must remain a genuinely useful conversation partner, not turn every exchange into a lesson.
- **Over-correction:** Too much feedback can create anxiety or stop the flow. Feedback needs selective, level-aware judgement.
- **Incorrect feedback:** The system can misunderstand speech or language context. It needs uncertainty-aware behaviour and a way for learners to flag unhelpful feedback.
- **Responsiveness:** Delays between learner speech and the AI's reply reduce the feeling of a live conversation.
- **Progress interpretation:** More detected issues can reflect more speaking, not worse performance. Dashboard measures need careful framing.
- **Privacy and cost:** The value and trade-offs of retaining audio, transcripts, and detailed conversation data remain undecided.
- **Open questions:** What learner controls should exist for feedback frequency and directness? What conversation topics launch first? What data, if any, should be retained after a session? Which real-time AI capability best meets quality, latency, and cost needs?

## 11. Success Metrics

- Completed live conversations per active learner per week
- Learner rating of conversation quality and helpfulness of light feedback
- Learner-reported rate of unhelpful or inaccurate feedback
- Time to a meaningful AI response after a learner finishes speaking
- Repeat usage and conversation duration
- Improvement in selected recurring patterns over time, interpreted alongside amount of speaking
