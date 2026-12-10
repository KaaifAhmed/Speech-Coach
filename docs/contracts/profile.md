# Component Contract: Profile Module

**Module:** Profile Module  
**Phase:** Phase 3 — Component Design  
**Source:** [docs/architecture-monolith.md](../architecture-monolith.md)  

## 1. Responsibilities

- Own `Learner` profile (`name`, `nativeLanguage`, `targetLanguage = "en"`, `proficiencyLevel`, `interests`, `feedbackPreference`) (`FR-01`, `FR-02`).
- Own `ProgressAggregate` and serve the progress dashboard (`FR-21`–`FR-24`).
- Record learner flags on unhelpful/inaccurate coaching or recap items (`FR-16`, `FR-20`).

## 2. Data Models (SQL)

### `Learner`
| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` (PK) | Unique learner ID |
| `name` | `String` | Learner's name for personalized conversation |
| `nativeLanguage` | `String` | e.g. `"Spanish"`, `"Urdu"` |
| `targetLanguage` | `String` | Fixed `"en"` for MVP (`FR-02`) |
| `proficiencyLevel` | `Enum` | `"beginner" \| "elementary" \| "intermediate" \| "upper_intermediate"` |
| `interests` | `JSON Array<String>` | Topics/interests for engaging conversations |
| `feedbackPreference` | `Enum` | `"minimal" \| "balanced" \| "detailed"` (`FR-14`) |
| `selectedAvatarId` | `String` | Selected AI avatar (chosen in Profile Page) |
| `createdAt` | `DateTime` | UTC timestamp |

### `ProgressAggregate`
| Field | Type | Notes |
| --- | --- | --- |
| `learnerId` | `UUID` (PK, FK → `Learner`) | Owner |
| `activityMeasures` | `JSON` | `{ totalSessions, totalMinutes, sessionsThisWeek, minutesThisWeek }` |
| `recurringPatternSummary` | `JSON Array` | `[{ feedbackArea, count, trendContext }]` |
| `strengthSummary` | `String` | Derived positive trend summary |
| `suggestedFocus` | `String` | Next recommended focus area |
| `updatedAt` | `DateTime` | UTC timestamp |

## 3. REST Endpoints

All user-level endpoints require `Authorization: Bearer <JWT>`, with `learnerId` derived from the verified token.

- `POST /api/learners` — Register / create learner profile + initial `ProgressAggregate` (public; returns `Learner` + JWT).
  - **Request:** `{ name, nativeLanguage, proficiencyLevel, interests, feedbackPreference }`
  - **Response (201):** `{ learner: Learner, token: String }`
- `GET /api/profile` — Fetch authenticated learner's profile.
- `PATCH /api/profile` — Update `name`, `proficiencyLevel`, `interests`, or `feedbackPreference`.
- `GET /api/dashboard` — Return `ProgressAggregate` + recent session topics (`FR-23`, no raw transcripts).
- `POST /api/feedback-flags` — Flag a coaching moment or recap item as unhelpful/inaccurate.
  - **Request:** `{ targetType: "coaching_moment" | "recap", targetId: UUID, reason?: String }`; for a recap, `targetId` is its session ID.
  - **Response (200):** `{ status: "recorded" }`

## 4. Internal Interface (Called by Conversation Module)

- `getLearnerContext(learnerId)` → `{ name, proficiencyLevel, interests, feedbackPreference }`
- `updateProgress(learnerId, durationSeconds, coachingMoments)` → Updates `ProgressAggregate` with contextualized trends (`FR-22`: pairs issue counts with `totalMinutes` spoken).
