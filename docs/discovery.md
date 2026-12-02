# Speech Coach: Program Description

*Working draft v0.1*

## 1. Overview

Speech Coach is a language learning program that listens to a learner speak in their target language, finds mistakes, and suggests improvements. It does not teach through fixed lessons. It analyses what the learner actually said and gives targeted feedback on it.

## 2. Goals

- Give the learner fast, specific feedback on real speech.
- Catch errors (grammar, word choice, pronunciation) and also suggest more natural alternatives for sentences that are correct but awkward.
- Explain *why* something is wrong so the learner improves, not just corrects.
- Track recurring mistakes over time.

## 3. Target User

Self-learners at beginner to upper-intermediate level who want speaking practice without a human tutor. Assume one target language and one native language per learner profile in v1.

## 4. Core Flow

1. **Capture:** The learner speaks (free talk, answering a prompt, or describing a picture/topic). Audio is recorded.
2. **Transcribe:** Speech-to-text converts audio into text, keeping word-level timestamps and confidence scores.
3. **Analyse:** The transcript (and audio, for pronunciation) is checked for issues.
4. **Feedback:** The learner sees their original sentence, the corrected version, and a short explanation for each issue.
5. **Practice:** The learner can re-say the corrected sentence and get re-checked.
6. **Log:** Mistakes are saved to the learner's history.

## 5. Analysis Categories

| Category | What it detects | Example |
| --- | --- | --- |
| Grammar | Tense, agreement, articles, prepositions, word order | "I goed to school" → "I went to school" |
| Vocabulary | Wrong word, false friends, repeated or weak words | "very big" → "huge" |
| Naturalness | Correct but unnatural phrasing, literal translations | Suggest idiomatic alternative |
| Pronunciation | Mispronounced words or sounds (low-confidence words, phoneme mismatch) | Flag word, show target sound |
| Fluency | Long pauses, filler words, restarts | "um" count, pause length |

Each issue gets a **severity** (blocks understanding / noticeable / minor polish) so the learner can prioritise.

## 6. Feedback Format

For every issue:

- What you said
- Suggested version
- Category and severity
- One or two sentence explanation
- Optional: a similar example sentence

End each session with a short summary: top 3 issues, one thing done well, and one suggested focus for next time.

## 7. Suggested Architecture

- **Frontend:** Mobile or web app with microphone capture and a feedback view.
- **Speech-to-text:** Cloud ASR API (or Whisper) returning transcript, timestamps, confidence.
- **Language analysis:** An LLM prompted to return structured JSON (issues, corrections, explanations, severity), given the learner's level and native language as context.
- **Pronunciation scoring:** Start with ASR confidence per word; add a dedicated pronunciation assessment service later.
- **Storage:** Sessions, transcripts, issues, and per-learner mistake stats.

## 8. Data Model (minimal)

- **Learner:** native language, target language, level
- **Session:** date, prompt, audio, transcript
- **Issue:** session, category, severity, original, suggestion, explanation
- **Progress:** issue counts by category and recurring patterns over time

## 9. MVP Scope

In:

- One target language
- Record, transcribe, get grammar/vocabulary/naturalness feedback
- Per-session feedback screen and summary

Out (later):

- Detailed pronunciation scoring
- Live conversation mode with real-time correction
- Spaced repetition drills built from past mistakes
- Multiple languages and voice-based AI conversation partner

## 10. Key Risks and Open Questions

- **Transcription errors:** ASR often "fixes" learner mistakes silently, hiding the very errors you want to catch. See the mitigation plan below.
- **Over-correction:** Flagging every minor thing overwhelms learners. Cap feedback per session and sort by severity.
- **Accuracy of explanations:** LLM feedback can be wrong. Plan a way for users to flag bad corrections.
- **Latency:** Feedback needs to arrive within a few seconds to feel useful.
- **Open questions:** 
Which language(s) first? English 
Free speech only, or prompted tasks too? Prompted tasks only for now. 
Real-time or after-the-fact feedback? after-the-fact
Mobile or web first? mobile

### Mitigating transcription errors

Measure the problem first, then configure and cross-check the ASR so it keeps what the learner actually said.

| Tactic | What it does | Phase |
| --- | --- | --- |
| Error preservation test | Record 50-100 sentences with deliberate errors across several accents. Measure the share of errors that survive in the transcript, and use it to compare ASR options. | MVP |
| Conservative ASR settings | Temperature 0, no previous-text conditioning, no grammatical initial prompt (Whisper). Use verbatim modes where a provider offers them. | MVP |
| Confidence signals | Pass low-confidence words to the analysis step as "uncertain" instead of treating the transcript as ground truth. | MVP |
| Transcript confirmation | Show "Here's what I heard" as editable text before analysis, so the learner can catch silent corrections. | MVP |
| Dual recognition | Run a strong-language-model ASR (Whisper) next to an acoustic-first model (e.g. wav2vec2 CTC). Disagreements suggest a silent correction. | If preservation rate is low |
| Forced alignment | For read-aloud or repeat-after-me tasks, align the audio to the expected text to see exactly where speech deviated. | Scripted practice only |
| Learner-speech models | Evaluate or fine-tune on non-native speech datasets (L2-ARCTIC, Speechocean762) and add phoneme-level recognition. | Later |

Known limit: near-identical sounds ("he go" vs "he goes") stay hard to catch with any ASR, so the confirmation step matters most there.

## 11. Success Metrics

- Drop in recurring mistake types over time
- Repeat usage (sessions per week)
- User rating of correction helpfulness
- Share of flagged corrections users report as wrong