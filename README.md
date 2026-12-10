# Speech Coach

## Local Development

### Start the backend

From the repository root:

```bash
cd backend/app
uvicorn main:app --port 9000 --reload
```

For a physical phone connecting over Wi-Fi, bind the backend to the network:

```bash
cd backend/app
uvicorn main:app --host 0.0.0.0 --port 9000 --reload
```

Android allows cleartext HTTP to all hosts so development and ngrok-provided
URLs work, and for `just_audio`'s local stream-audio proxy. This includes
unencrypted traffic on any network; use HTTPS URLs for production backends.

### Gemini Live voice provider

Set `SPEECHCOACH_VOICE_PROVIDER_MODE=cloud` and `SPEECHCOACH_GEMINI_API_KEY` in
`backend/.env` to use Gemini Live. The default model is `gemini-4-live`; override
it with `SPEECHCOACH_GEMINI_LIVE_MODEL` if needed.

The backend opens a Live connection to generate the session greeting and reuses
that connection for the WebSocket conversation. It streams microphone chunks
as mono 16 kHz PCM and forwards Gemini's 24 kHz response audio as PCM chunks.
The client combines the chunks into one WAV and plays it as a single source
after the turn completes, avoiding audible gaps between many tiny player
sources. This adds a short wait until response generation finishes. Input and
output transcripts are provided by the same Live session; no separate cloud
STT or TTS request is made for turns. If a Live socket closes while audio is
being sent, the backend opens a fresh Live session and replays the buffered
audio for that turn. If streaming recovery fails or the socket closes at
turn-end, the backend retries the turn as a one-shot Live exchange, resets any
partial audio playback, and attempts to restore streaming for later turns.
Gemini Live does not provide an STT confidence score. To keep the uncertainty
gate usable, the cloud provider assigns Live transcripts a fixed synthetic
confidence proxy of `0.70` (the existing minimum threshold) and clearly treats
it as an uncalibrated placeholder, not a score returned by Gemini. A separate
structured model call generates optional coaching; candidate coaching
confidence and the existing preference, level, and frequency gates still
apply.

For audio diagnostics, the backend saves Gemini Live greeting and response
audio as WAV files under `backend/audio_dumps/` by default. Override the
directory with `SPEECHCOACH_DEBUG_AUDIO_DUMP_DIR`; use an absolute path or a
path relative to `backend/`. These files contain spoken conversation audio and
should be deleted when no longer needed.

To compare what reached the Flutter client, use the download icon in the
conversation app bar after a response. It saves the exact assembled WAV bytes
the app received and is about to play; on Flutter web, the browser downloads
the file.

### Run in Chrome

With the backend running locally on port `9000`, start the Flutter web app:

```bash
cd frontend
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:9000
```

### Run the Android app

From the repository root, run on the Android emulator (the emulator uses `10.0.2.2` to reach services on the development computer):

```bash
cd frontend
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:9000
```

For a USB-connected phone with USB debugging enabled, forward the backend port and use the phone's localhost:

```bash
adb reverse tcp:9000 tcp:9000
cd frontend
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:9000
```

For a phone on the same Wi-Fi network, replace `192.168.1.20` with the development computer's LAN IP:

```bash
cd frontend
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:9000
```

### Build a release APK

Build for the Android emulator:

```bash
cd frontend
flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:9000
```

To build for a USB-connected phone, run `adb reverse tcp:9000 tcp:9000` first and replace the API URL with `http://127.0.0.1:9000`. For Wi-Fi, use the computer's LAN IP and start the backend with `--host 0.0.0.0`.

The APK is written to `frontend/build/app/outputs/flutter-apk/app-release.apk`. If Flutter cannot find the Android SDK, install it and check `flutter doctor`; accept Android licenses with `flutter doctor --android-licenses`.
