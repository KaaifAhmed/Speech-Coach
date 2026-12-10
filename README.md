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

### Gemini Live voice provider

Set `SPEECHCOACH_VOICE_PROVIDER_MODE=cloud` and `SPEECHCOACH_GEMINI_API_KEY` in
`backend/.env` to use Gemini Live. The default model is `gemini-4-live`; override
it with `SPEECHCOACH_GEMINI_LIVE_MODEL` if needed.

The backend sends microphone audio as mono 16 kHz PCM and receives the learner
transcript, spoken response, and response transcript from one Gemini Live
interaction. Gemini Live returns 24 kHz PCM, which the backend wraps as WAV for
the current mobile client. This uses Live's native audio and transcription
features rather than separate cloud STT and TTS requests. Gemini Live does not
provide an STT confidence score, so the existing uncertainty gate suppresses
coaching moments for this provider.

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
