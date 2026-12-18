# TalkingBud / SpeechCoach

TalkingBud (the SpeechCoach project) is a mobile-first spoken-English
conversation app. It gives learners an AI speaking partner, adapts language
coaching to the learner's profile, and provides session recaps and progress
summaries.

The primary experience is a live conversation with an animated companion:

- Personalized greeting based on the learner's name, interests, and level
- Microphone recording and streaming voice interaction
- Real-time learner and AI transcripts
- Selective, level-aware coaching for grammar, vocabulary, naturalness, and
  clarity
- End-of-session recaps with strengths, improvements, and a next focus
- Profile settings and a progress dashboard
- Previous conversations and feedback flagging
- Android, iOS, web, Windows, macOS, and Linux Flutter targets

## Technology

| Area | Technology |
| --- | --- |
| Mobile and desktop client | Flutter / Dart |
| Backend | Python 3.11+, FastAPI |
| Data | SQLite through SQLAlchemy (the MVP default) |
| Authentication | JWT bearer token |
| Live voice transport | WebSocket audio and control frames |
| Cloud voice/AI | Google Gemini Live plus structured Gemini coaching |
| Local development | Deterministic mock voice provider |

The backend is a modular monolith containing a Profile module and a
Conversation module. Design details are available in
[docs/architecture-monolith.md](docs/architecture-monolith.md).

## Repository layout

```text
backend/
  app/
    profile/          Profile, dashboard, and feedback APIs
    conversation/     Sessions, WebSocket voice flow, coaching, and recaps
    auth.py           JWT creation and validation
    config.py         Environment settings
    database.py       SQLAlchemy setup
    main.py           FastAPI application
  tests/              Backend pytest suite

frontend/
  lib/
    core/             API, WebSocket, theme, and navigation
    models/           Flutter response models
    services/         Audio and secure token storage
    state/            Shared application state
    ui/               Screens and widgets
  test/               Flutter widget and audio tests

docs/
  srs.md              Product requirements
  architecture-monolith.md
  contracts/          Backend, profile, and conversation contracts
```

## Prerequisites

- Python 3.11 or newer
- Flutter 3.50+ and Dart 3.14+ for the checked-in frontend configuration
- Android SDK/Android Studio for Android builds
- Google Gemini API credentials for cloud voice mode

The backend can be run without an API key in mock mode.

## Quick start

### 1. Configure the backend

From the repository root:

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
python -m pip install -e ".[dev]"
```

Create `backend/.env` if needed:

```dotenv
# Mock mode needs no API key and is useful for local UI/API development.
SPEECHCOACH_VOICE_PROVIDER_MODE=mock
SPEECHCOACH_JWT_SECRET=replace-with-a-long-random-development-secret

# For Gemini Live cloud mode:
# SPEECHCOACH_VOICE_PROVIDER_MODE=cloud
# SPEECHCOACH_GEMINI_API_KEY=your-gemini-api-key
# SPEECHCOACH_GEMINI_LIVE_MODEL=gemini-4-live
# SPEECHCOACH_LLM_MODEL=gemini-3.5-flash-lite
```

Available settings:

| Environment variable | Default | Purpose |
| --- | --- | --- |
| `SPEECHCOACH_DATABASE_URL` | `sqlite:///./speechcoach.db` | SQLAlchemy database URL |
| `SPEECHCOACH_VOICE_PROVIDER_MODE` | `cloud` | `mock`, `cloud`, or `local` |
| `SPEECHCOACH_GEMINI_API_KEY` | empty | Gemini API credential |
| `SPEECHCOACH_GEMINI_LIVE_MODEL` | `gemini-4-live` | Gemini Live model |
| `SPEECHCOACH_LLM_MODEL` | `gemini-3.5-flash-lite` | Structured coaching model |
| `SPEECHCOACH_JWT_SECRET` | development-only value | JWT signing secret |
| `SPEECHCOACH_DEBUG_AUDIO_DUMP_DIR` | `audio_dumps` | WAV diagnostics directory, relative to `backend/` or absolute |

The `local` provider mode is reserved and is not fully implemented. For local
development, use `mock` until a local STT/LLM/TTS implementation is configured.

### 2. Start the backend

From the repository root:

```bash
cd backend
source .venv/bin/activate
uvicorn app.main:app --host 127.0.0.1 --port 9000 --reload
```

The API is available at `http://127.0.0.1:9000`. Interactive API documentation
is available at:

- Swagger UI: `http://127.0.0.1:9000/docs`
- OpenAPI JSON: `http://127.0.0.1:9000/openapi.json`

To reach the backend from a phone or another device, listen on all interfaces:

```bash
uvicorn app.main:app --host 0.0.0.0 --port 9000 --reload
```

Use the device's development-computer LAN IP as the Flutter API URL. Development
use only: cleartext HTTP is not recommended for production.

### 3. Start the Flutter app

Chrome:

```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:9000
```

Android emulator:

```bash
cd frontend
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:9000
```

USB-connected Android phone:

```bash
adb reverse tcp:9000 tcp:9000
cd frontend
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:9000
```

Phone on the same Wi-Fi network:

```bash
cd frontend
flutter run --dart-define=API_BASE_URL=http://{LAN-IP}:9000
```

Replace `192.168.1.20` with the development computer's LAN IP.

The WebSocket URL is derived automatically from `API_BASE_URL`, changing
`http://` to `ws://` or `https://` to `wss://`.

## Cloud Gemini Live voice

Set `SPEECHCOACH_VOICE_PROVIDER_MODE=cloud` and provide
`SPEECHCOACH_GEMINI_API_KEY` in `backend/.env`.

The cloud flow:

1. The backend opens Gemini Live for a personalized greeting.
2. A conversation session opens a Live connection on the first learner audio.
3. Microphone chunks are sent as mono 16 kHz PCM.
4. Gemini response audio is streamed to Flutter as mono 24 kHz PCM.
5. Flutter assembles the response as one WAV and plays it after the turn.
6. Gemini Live input/output transcripts are used for conversation updates.
7. A separate structured model call generates optional coaching.

Gemini Live does not return an STT confidence score. TalkingBud therefore uses
the existing 0.70 uncertainty threshold as a synthetic proxy for Live
transcripts. This value is **not** a calibrated Gemini accuracy score. Coaching
can proceed only through the normal coaching confidence, level, preference,
and frequency gates.

If a Live socket closes during audio, the backend opens a fresh Live session,
replays buffered audio, and may retry the turn as a one-shot Live exchange.
Audio and partial state are reset so that recovery does not leave stale response
audio on the client.

### Audio diagnostics

The backend can save Gemini greeting and response WAV files under
`backend/audio_dumps/`:

```dotenv
SPEECHCOACH_DEBUG_AUDIO_DUMP_DIR=audio_dumps
```

Use an absolute path or a path relative to `backend/`. The conversation app bar
also provides a download control that saves the exact assembled WAV bytes
received by Flutter. These files contain spoken audio and should be deleted
when no longer needed.

## API overview

All learner endpoints and WebSocket connections require JWT authentication.
Create a learner first; the response contains the bearer token.

### Profile

| Method | Path | Purpose |
| --- | --- | --- |
| `POST` | `/api/learners` | Register a learner and receive a JWT |
| `GET` | `/api/profile` | Fetch the learner profile |
| `PATCH` | `/api/profile` | Update profile or avatar settings |
| `GET` | `/api/dashboard` | Fetch progress and activity aggregates |
| `POST` | `/api/feedback-flags` | Flag coaching or recap feedback |

### Conversation

| Method | Path | Purpose |
| --- | --- | --- |
| `GET` | `/api/sessions` | List previous sessions |
| `POST` | `/api/sessions` | Start a session and receive a greeting |
| `GET` | `/api/sessions/{sessionId}/turns` | Fetch persisted turn text |
| `POST` | `/api/sessions/{sessionId}/end` | Complete the session and create a recap |
| `GET` | `/api/sessions/{sessionId}/recap` | Fetch an existing recap |
| `WS` | `/ws/sessions/{sessionId}?token={jwt}` | Stream microphone, transcripts, coaching, and AI audio |

Example registration:

```bash
curl -X POST http://127.0.0.1:9000/api/learners \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Sam",
    "nativeLanguage": "English",
    "proficiencyLevel": "intermediate",
    "interests": ["travel", "technology"],
    "feedbackPreference": "balanced",
    "selectedAvatarId": "avatar_1"
  }'
```

Use the returned `token` as `Authorization: Bearer <token>`.

## Testing

Backend:

```bash
cd backend
source .venv/bin/activate
python -m pytest
```

Flutter:

```bash
cd frontend
flutter test
```

Static analysis:

```bash
cd frontend
flutter analyze
```

## Android build

Android emulator:

```bash
cd frontend
flutter build apk --release \
  --dart-define=API_BASE_URL=http://10.0.2.2:9000
```

USB-connected phone with port forwarding:

```bash
adb reverse tcp:9000 tcp:9000
cd frontend
flutter build apk --release \
  --dart-define=API_BASE_URL=http://127.0.0.1:9000
```

The APK is written to
`frontend/build/app/outputs/flutter-apk/app-release.apk`. If Flutter cannot find
the Android SDK, run `flutter doctor` and accept licenses with
`flutter doctor --android-licenses`.

## Documentation

- [Software requirements](docs/srs.md)
- [Discovery notes](docs/discovery.md)
- [Monolith architecture](docs/architecture-monolith.md)
- [On-device alternative](docs/architecture-on-device.md)
- [SDLC summary](docs/sdlc.md)
- [Flutter design](docs/flutter-design.md)
- [Project context](docs/context.md)
- [Client contract](docs/contracts/client.md)
- [Profile contract](docs/contracts/profile.md)
- [Conversation contract](docs/contracts/conversation.md)

## Data and privacy

The MVP stores learner profiles, conversation-derived turn text, session
metadata, coaching moments, recaps, and progress aggregates in SQLite. Raw
microphone audio is streamed for the active turn and is not the default
persistent database payload. Debug WAV dumps are opt-in and may contain personal
speech.

Before deploying, change `SPEECHCOACH_JWT_SECRET`, restrict CORS origins,
configure HTTPS/WSS, provide a persistent database, define retention and deletion
rules, and review provider logging/data policies. Do not commit API keys or
`.env` files.
