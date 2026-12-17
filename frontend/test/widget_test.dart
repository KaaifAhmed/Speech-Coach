import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:speech_coach/core/network/api_client.dart';
import 'package:speech_coach/core/network/ws_client.dart';
import 'package:speech_coach/models/active_session_state.dart';
import 'package:speech_coach/models/coaching_moment.dart';
import 'package:speech_coach/models/conversation_session_summary.dart';
import 'package:speech_coach/models/conversation_recap.dart';
import 'package:speech_coach/models/learner_profile.dart';
import 'package:speech_coach/models/progress_dashboard.dart';
import 'package:speech_coach/ui/widgets/ai_avatar_widget.dart';
import 'package:speech_coach/ui/widgets/coaching_history.dart';
import 'package:speech_coach/ui/widgets/coaching_moment_card.dart';
import 'package:speech_coach/ui/widgets/coaching_overlay.dart';
import 'package:speech_coach/ui/widgets/connection_banner.dart';
import 'package:speech_coach/ui/widgets/conversation_drawer.dart';
import 'package:speech_coach/ui/widgets/transcription_box.dart';
import 'package:speech_coach/services/auth_storage.dart';
import 'package:speech_coach/services/audio_service.dart';
import 'package:speech_coach/state/app_state.dart';
import 'package:speech_coach/ui/screens/conversation_screen.dart';
import 'package:speech_coach/ui/screens/onboarding_screen.dart';
import 'package:speech_coach/ui/screens/profile_settings_screen.dart';
import 'package:speech_coach/ui/screens/recap_screen.dart';

class _TestAuthStorage extends AuthStorage {
  bool tokenCleared = false;

  @override
  Future<String?> getToken() async => 'test-token';

  @override
  Future<void> clearToken() async {
    tokenCleared = true;
  }
}

class _FailingAudioService extends AudioService {
  @override
  Future<void> startRecording(void Function(Uint8List chunk) onChunk) async {
    throw StateError('permission denied');
  }
}

class _TestAudioService extends AudioService {
  final List<Uint8List> playedAudio = [];
  Object? playError;
  bool recordingStopped = false;
  bool playbackStopped = false;
  int recordingStartCount = 0;
  Completer<void>? playbackStartCompleter;
  Completer<void>? playbackCompleter;

  @override
  Future<void> startRecording(void Function(Uint8List chunk) onChunk) async {
    recordingStartCount++;
  }

  @override
  Future<void> stopRecording() async {
    recordingStopped = true;
  }

  @override
  Future<void> stopPlayback() async {
    playbackStopped = true;
  }

  @override
  Future<void> playBytes(
    Uint8List bytes, {
    void Function()? onPlaybackStarted,
  }) async {
    playedAudio.add(bytes);
    if (playError case final error?) {
      throw error;
    }
    await playbackStartCompleter?.future;
    onPlaybackStarted?.call();
    await playbackCompleter?.future;
  }
}

class _TestWsClient extends WsClient {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  @override
  Stream<Map<String, dynamic>> get events => _events.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  void emit(Map<String, dynamic> event) => _events.add(event);

  bool disconnected = false;

  @override
  Future<void> disconnect() async {
    disconnected = true;
  }

  @override
  Future<void> connect(String sessionId, {String? jwtToken}) async {}

  @override
  void dispose() {
    _events.close();
    _errors.close();
  }
}

void main() {
  testWidgets('Profile settings logout clears auth and returns to onboarding', (
    tester,
  ) async {
    final authStorage = _TestAuthStorage();
    final audioService = _TestAudioService();
    final wsClient = _TestWsClient();
    final state =
        AppState(
            apiClient: ApiClient(
              authStorage: authStorage,
              httpClient: MockClient((_) async => http.Response('', 500)),
            ),
            authStorage: authStorage,
            audioService: audioService,
            wsClient: wsClient,
          )
          ..learner = const LearnerProfile(
            id: 'learner-1',
            name: 'Sam',
            nativeLanguage: 'Urdu',
            proficiencyLevel: 'intermediate',
            interests: [],
            feedbackPreference: 'balanced',
          )
          ..activeSession = const ActiveSessionState(sessionId: 'session-1');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: ProfileSettingsScreen()),
      ),
    );

    await tester.tap(find.text('Log out'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(authStorage.tokenCleared, isTrue);
    expect(audioService.recordingStopped, isTrue);
    expect(wsClient.disconnected, isTrue);
    expect(state.learner, isNull);
    expect(state.activeSession, isNull);
    state.dispose();
  });

  testWidgets('Returning from recap starts a new conversation', (tester) async {
    final authStorage = _TestAuthStorage();
    final state =
        AppState(
            apiClient: ApiClient(
              authStorage: authStorage,
              httpClient: MockClient((request) async {
                expect(request.method, 'POST');
                expect(request.url.path, '/api/sessions');
                return http.Response(
                  jsonEncode({
                    'id': 'new-session',
                    'learnerId': 'learner-1',
                    'startedAt': '2026-12-10T12:00:00Z',
                    'endedAt': null,
                    'durationSeconds': 0,
                    'status': 'active',
                    'greetingText': 'Welcome back!',
                    'greetingAudioBase64': '',
                  }),
                  201,
                );
              }),
            ),
            authStorage: authStorage,
            wsClient: _TestWsClient(),
            audioService: _TestAudioService(),
          )
          ..activeSession = const ActiveSessionState(sessionId: 'ended-session')
          ..latestRecap = const ConversationRecap(
            sessionId: 'ended-session',
            summary: 'Nice work!',
            strengths: [],
            focusAreas: [],
            coachingMoments: [],
          );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: ConversationScreen()),
      ),
    );
    await tester.pump();
    Navigator.of(tester.element(find.byType(ConversationScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => const RecapScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Back to Conversation'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(RecapScreen), findsNothing);
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(find.text('Start Conversation'), findsNothing);
    state.dispose();
  });

  testWidgets('WebSocket replies and transcripts render in the conversation', (
    tester,
  ) async {
    final authStorage = _TestAuthStorage();
    final wsClient = _TestWsClient();
    final audioService = _TestAudioService()
      ..playError = StateError('unsupported audio');
    final state = AppState(
      apiClient: ApiClient(
        authStorage: authStorage,
        httpClient: MockClient((_) async => http.Response('', 500)),
      ),
      authStorage: authStorage,
      wsClient: wsClient,
      audioService: audioService,
    )..activeSession = const ActiveSessionState(sessionId: 'session-1');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: ConversationScreen()),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.lightbulb_outline), findsOneWidget);
    final microphoneTopBeforeCoaching = tester.getTopLeft(
      find.byIcon(Icons.mic),
    );

    wsClient.emit({'type': 'user_transcript', 'text': 'I like hiking.'});
    wsClient.emit({
      'type': 'ai_response',
      'text': 'Where do you like to hike?',
      'audioBase64': base64Encode(Uint8List.fromList([0x52, 0x49, 0x46, 0x46])),
    });
    wsClient.emit({
      'type': 'ai_response',
      'text': 'I like mountain trails.',
      'audioBase64': base64Encode(
        Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0x02]),
      ),
    });
    await tester.pump(const Duration(milliseconds: 300));

    wsClient.emit({
      'type': 'coaching_moment',
      'moment': {
        'id': 'cm-1',
        'category': 'correction',
        'originalText': 'I am agree',
        'suggestedText': 'I agree',
        'explanation': 'Remove "am".',
      },
    });
    wsClient.emit({
      'type': 'coaching_moment',
      'moment': {
        'id': 'cm-2',
        'category': 'naturalness',
        'originalText': 'I like mountain trails',
        'suggestedText': 'I enjoy mountain trails',
        'explanation': 'This sounds more natural.',
      },
    });
    await tester.pump(const Duration(milliseconds: 300));
    final microphoneTopAfterCoaching = tester.getTopLeft(
      find.byIcon(Icons.mic),
    );

    expect(state.activeSession!.liveTranscript, hasLength(3));
    expect(microphoneTopAfterCoaching, microphoneTopBeforeCoaching);
    expect(find.byIcon(Icons.lightbulb_outline), findsOneWidget);
    expect(find.text('I like hiking.'), findsNothing);
    expect(find.text('Where do you like to hike?'), findsOneWidget);
    expect(audioService.playedAudio, [
      [0x52, 0x49, 0x46, 0x46],
      [0x52, 0x49, 0x46, 0x46, 0x02],
    ]);
    expect(find.text('I like mountain trails.'), findsOneWidget);
    expect(find.text('Try: "I am agree"'), findsNothing);
    expect(
      find.textContaining('I enjoy mountain trails', findRichText: true),
      findsOneWidget,
    );
    expect(
      tester
          .getBottomLeft(
            find.textContaining('I enjoy mountain trails', findRichText: true),
          )
          .dy,
      lessThan(microphoneTopAfterCoaching.dy),
    );
    expect(state.errorMessage, contains('Could not play AI audio'));
    expect(find.textContaining('unsupported audio'), findsOneWidget);
    state.dispose();
  });

  testWidgets('Streamed AI audio plays continuously after the final event', (
    tester,
  ) async {
    final authStorage = _TestAuthStorage();
    final wsClient = _TestWsClient();
    final audioService = _TestAudioService();
    final state = AppState(
      apiClient: ApiClient(
        authStorage: authStorage,
        httpClient: MockClient((_) async => http.Response('', 500)),
      ),
      authStorage: authStorage,
      wsClient: wsClient,
      audioService: audioService,
    )..activeSession = const ActiveSessionState(sessionId: 'session-1');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: ConversationScreen()),
      ),
    );
    await tester.pump();

    wsClient.emit({
      'type': 'ai_audio_chunk',
      'pcmBase64': base64Encode(Uint8List.fromList([1, 2, 3, 4])),
    });
    await tester.pump();

    expect(audioService.playedAudio, isEmpty);
    expect(state.activeSession!.isAiSpeaking, isTrue);
    expect(state.activeSession!.avatarState, AvatarState.processing);

    wsClient.emit({'type': 'ai_audio_reset'});
    await tester.pump();

    expect(audioService.playbackStopped, isTrue);
    expect(state.activeSession!.isAiSpeaking, isTrue);
    expect(state.activeSession!.avatarState, AvatarState.processing);

    wsClient.emit({
      'type': 'ai_audio_chunk',
      'pcmBase64': base64Encode(Uint8List.fromList([5, 6, 7, 8])),
    });
    wsClient.emit({
      'type': 'ai_response',
      'text': 'A streamed reply.',
      'audioStreamComplete': true,
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(audioService.playedAudio, hasLength(1));
    expect(audioService.playedAudio.single.sublist(0, 4), [
      0x52,
      0x49,
      0x46,
      0x46,
    ]);
    expect(audioService.playedAudio.single.sublist(44), [5, 6, 7, 8]);
    expect(state.activeSession!.isAiSpeaking, isFalse);
    expect(state.activeSession!.lastAiReply, 'A streamed reply.');
    state.dispose();
  });

  test(
    'Microphone stays disabled until the response finishes playing',
    () async {
      final authStorage = _TestAuthStorage();
      final wsClient = _TestWsClient();
      final audioService = _TestAudioService()
        ..playbackStartCompleter = Completer<void>()
        ..playbackCompleter = Completer<void>();
      final state =
          AppState(
              apiClient: ApiClient(
                authStorage: authStorage,
                httpClient: MockClient((_) async => http.Response('', 500)),
              ),
              authStorage: authStorage,
              wsClient: wsClient,
              audioService: audioService,
            )
            ..activeSession = const ActiveSessionState(
              sessionId: 'session-1',
              isUserSpeaking: true,
            );

      await state.endUserTurn();
      expect(state.activeSession!.isAiSpeaking, isTrue);
      expect(state.activeSession!.avatarState, AvatarState.processing);

      wsClient.emit({
        'type': 'ai_response',
        'text': 'A spoken response.',
        'audioBase64': base64Encode(
          Uint8List.fromList([0x52, 0x49, 0x46, 0x46]),
        ),
      });
      await Future<void>.delayed(Duration.zero);
      expect(state.activeSession!.avatarState, AvatarState.processing);

      audioService.playbackStartCompleter!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(state.activeSession!.avatarState, AvatarState.speaking);

      await state.startUserTurn();
      expect(audioService.recordingStartCount, 0);
      expect(state.activeSession!.isAiSpeaking, isTrue);

      audioService.playbackCompleter!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(state.activeSession!.isAiSpeaking, isFalse);
      expect(state.activeSession!.avatarState, AvatarState.idle);

      await state.startUserTurn();
      expect(audioService.recordingStartCount, 1);
      expect(state.activeSession!.avatarState, AvatarState.listening);
      state.dispose();
    },
  );

  testWidgets('Microphone startup failures are shown instead of uncaught', (
    tester,
  ) async {
    final authStorage = _TestAuthStorage();
    final state = AppState(
      apiClient: ApiClient(
        authStorage: authStorage,
        httpClient: MockClient((_) async => http.Response('', 500)),
      ),
      authStorage: authStorage,
      audioService: _FailingAudioService(),
    )..activeSession = const ActiveSessionState(sessionId: 'session-1');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: ConversationScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.mic).last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.textContaining('Check your browser permission'),
      findsOneWidget,
    );
    expect(find.textContaining('permission denied'), findsNWidgets(2));
    state.dispose();
  });

  test('AppState loads session history from the sessions endpoint', () async {
    final authStorage = _TestAuthStorage();
    final httpClient = MockClient((request) async {
      expect(request.url.path, '/api/sessions');
      return http.Response(
        jsonEncode([
          {
            'id': 'session-1',
            'startedAt': '2026-12-10T11:30:00+05:00',
            'status': 'completed',
          },
        ]),
        200,
      );
    });
    final state = AppState(
      apiClient: ApiClient(
        authStorage: authStorage,
        httpClient: httpClient,
        baseUrl: 'http://127.0.0.1:9000',
      ),
      authStorage: authStorage,
    );

    await state.fetchSessions();

    expect(state.sessions, hasLength(1));
    expect(state.sessions.single.id, 'session-1');
    expect(state.sessionsErrorMessage, isNull);
    state.dispose();
  });

  testWidgets('selecting a previous conversation shows its recap inline', (
    tester,
  ) async {
    final authStorage = _TestAuthStorage();
    final httpClient = MockClient((request) async {
      expect(request.url.path, '/api/sessions/session-1/recap');
      return http.Response(
        jsonEncode({
          'id': 'recap-1',
          'sessionId': 'session-1',
          'selectedImprovementSummaries': ['Use more descriptive words.'],
          'positiveObservation': 'You expressed your ideas clearly.',
          'nextFocus': 'Practice descriptive vocabulary.',
          'createdAt': '2026-12-10T11:30:00+05:00',
        }),
        200,
      );
    });
    final state =
        AppState(
            apiClient: ApiClient(
              authStorage: authStorage,
              httpClient: httpClient,
              baseUrl: 'http://127.0.0.1:9000',
            ),
            authStorage: authStorage,
          )
          ..sessions = [
            ConversationSessionSummary(
              id: 'session-1',
              startedAt: DateTime(2026, 12, 10, 11, 30),
              status: 'completed',
            ),
          ];
    final scaffoldKey = GlobalKey<ScaffoldState>();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            key: scaffoldKey,
            drawer: const ConversationDrawer(),
            body: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => scaffoldKey.currentState!.openDrawer(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Conversation').first);
    await tester.pumpAndSettle();

    expect(find.text("Here's your recap."), findsOneWidget);
    expect(find.text('You expressed your ideas clearly.'), findsOneWidget);
    expect(find.text('Back to Conversation'), findsOneWidget);
    state.dispose();
  });

  test('Models deserialize from JSON', () {
    final learner = LearnerProfile.fromJson({
      'id': 'l-1',
      'name': 'Ana',
      'nativeLanguage': 'Urdu',
      'proficiencyLevel': 'intermediate',
      'interests': ['Travel'],
      'feedbackPreference': 'balanced',
      'selectedAvatarId': 'avatar_2',
    });
    expect(learner.name, 'Ana');
    expect(learner.targetLanguage, 'en');
    expect(learner.selectedAvatarId, 'avatar_2');

    final dashboard = ProgressDashboard.fromJson({
      'progress': {
        'activityMeasures': {'totalSessions': 3, 'totalMinutes': 15},
        'recurringPatternSummary': [],
        'strengthSummary': 'Vocabulary',
        'suggestedFocus': 'Past tense',
      },
      'recentTopics': ['Coffee Shop'],
    });
    expect(dashboard.totalSessions, 3);
    expect(dashboard.totalSpeakingMinutes, 15);

    final session = ConversationSessionSummary.fromJson({
      'id': 's-1',
      'startedAt': '2026-12-10T11:30:00+05:00',
      'status': 'completed',
    });
    expect(session.id, 's-1');
    expect(session.startedAt, DateTime.parse('2026-12-10T11:30:00+05:00'));
    expect(session.status, 'completed');

    final recap = ConversationRecap.fromJson({
      'sessionId': 's-1',
      'positiveObservation': 'Great chat!',
      'selectedImprovementSummaries': ['Prepositions'],
      'nextFocus': 'Past tense',
    });
    expect(recap.summary, 'Great chat!');
    expect(recap.focusAreas, contains('Prepositions'));
  });

  testWidgets('AiAvatarWidget and TranscriptionBox render', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AiAvatarWidget(
                avatarId: 'avatar_1',
                avatarState: AvatarState.speaking,
              ),
              TranscriptionBox(
                entries: [
                  TranscriptEntry(role: 'ai', text: 'Earlier reply'),
                  TranscriptEntry(role: 'ai', text: 'Hello!'),
                  TranscriptEntry(role: 'learner', text: 'Hi there!'),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(AiAvatarWidget), findsOneWidget);
    expect(find.text('Hello!'), findsOneWidget);
    expect(find.text('Hi there!'), findsOneWidget);
    expect(find.text('Earlier reply'), findsNothing);
    expect(find.text('AI:'), findsNothing);
    expect(find.text('You:'), findsNothing);

    final aiTranscriptRect = tester.getRect(find.text('Hello!'));
    final learnerTranscriptRect = tester.getRect(find.text('Hi there!'));
    expect(learnerTranscriptRect.right, greaterThan(aiTranscriptRect.right));
  });

  testWidgets('TranscriptionBox fits short text and caps long text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TranscriptionBox(
            entries: [TranscriptEntry(role: 'ai', text: 'Short reply.')],
          ),
        ),
      ),
    );
    final shortHeight = tester
        .getSize(find.byKey(const ValueKey('transcription-box')))
        .height;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TranscriptionBox(
            entries: [
              TranscriptEntry(
                role: 'ai',
                text: List.filled(300, 'A longer transcript.').join(' '),
              ),
              TranscriptEntry(
                role: 'learner',
                text: List.filled(300, 'Another longer transcript.').join(' '),
              ),
            ],
          ),
        ),
      ),
    );
    final longHeight = tester
        .getSize(find.byKey(const ValueKey('transcription-box')))
        .height;

    expect(shortHeight, lessThan(120));
    expect(longHeight, greaterThan(shortHeight));
    expect(longHeight, lessThanOrEqualTo(180));
  });

  testWidgets('AiAvatarWidget shows a lightweight processing animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AiAvatarWidget(
            avatarId: 'avatar_1',
            avatarState: AvatarState.processing,
          ),
        ),
      ),
    );

    expect(find.byType(AiAvatarWidget), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('CoachingMomentCard renders and triggers flag', (tester) async {
    var flagged = false;
    const moment = CoachingMoment(
      id: 'cm-1',
      category: 'naturalness',
      originalText: 'I am agree',
      suggestedText: 'I agree',
      explanation: 'No "am" needed before "agree".',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CoachingMomentCard(
            moment: moment,
            onFlag: () => flagged = true,
          ),
        ),
      ),
    );

    expect(find.text('A more natural way:'), findsOneWidget);
    expect(find.textContaining('I agree', findRichText: true), findsOneWidget);
    expect(
      find.text('Tip: No "am" needed before "agree".'),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.outlined_flag));
    expect(flagged, isTrue);
  });

  testWidgets('ConnectionBanner triggers Retry and End & Save', (tester) async {
    var retried = false;
    var ended = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionBanner(
            onRetry: () => retried = true,
            onEndAndSave: () => ended = true,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Retry Connection'));
    await tester.tap(find.text('End & Save Session'));
    expect(retried, isTrue);
    expect(ended, isTrue);
  });

  testWidgets('CoachingOverlay animates, acknowledges, and hides', (
    tester,
  ) async {
    String? acknowledgedId;
    const moment = CoachingMoment(
      id: 'cm-99',
      category: 'correction',
      originalText: 'I *goed* home.',
      suggestedText: 'I *went* home.',
      explanation: 'Use went for past tense.',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CoachingOverlay(
            moment: moment,
            onAcknowledge: (id) => acknowledgedId = id,
            onFlag: (_) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Got it'), findsOneWidget);
    await tester.ensureVisible(find.text('Got it'));
    await tester.tap(find.text('Got it'));
    expect(acknowledgedId, 'cm-99');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CoachingOverlay(
            moment: null,
            onAcknowledge: (_) {},
            onFlag: (_) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Got it'), findsNothing);
  });

  testWidgets('CoachingHistoryButton shows unread dot and opens sheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => CoachingHistoryButton(
              hasUnread: true,
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => CoachingHistorySheet(
                    moments: const [
                      CoachingMoment(
                        id: 'cm-1',
                        category: 'naturalness',
                        originalText: 'I am agree',
                        suggestedText: 'I agree',
                        explanation: 'No am needed.',
                      ),
                    ],
                    onFlag: (_) {},
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('coaching-unread-dot')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.lightbulb_outline));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Coaching History'), findsOneWidget);
    expect(find.text('Tip: No am needed.'), findsOneWidget);
  });
}
