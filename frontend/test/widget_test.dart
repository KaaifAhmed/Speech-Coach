import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:speech_coach/core/network/api_client.dart';
import 'package:speech_coach/core/network/ws_client.dart';
import 'package:speech_coach/models/coaching_moment.dart';
import 'package:speech_coach/models/conversation_recap.dart';
import 'package:speech_coach/models/learner_profile.dart';
import 'package:speech_coach/models/progress_dashboard.dart';
import 'package:speech_coach/models/active_session_state.dart';
import 'package:speech_coach/services/audio_service.dart';
import 'package:speech_coach/services/auth_storage.dart';
import 'package:speech_coach/state/app_state.dart';
import 'package:speech_coach/ui/widgets/coaching_moment_card.dart';
import 'package:speech_coach/ui/widgets/connection_banner.dart';

class _FailingAudioService extends AudioService {
  _FailingAudioService(this.error);

  final Object error;

  @override
  Future<void> startRecording(void Function(Uint8List chunk) onChunk) async {
    throw error;
  }

  @override
  void dispose() {}
}

class _RecordingWsClient extends WsClient {
  final List<Uint8List> sentChunks = [];
  bool didEndTurn = false;

  @override
  bool get isConnected => true;

  @override
  void sendAudioChunk(Uint8List bytes) {
    sentChunks.add(Uint8List.fromList(bytes));
  }

  @override
  void sendTurnEnd() {
    didEndTurn = true;
  }
}

class _RecordingHttpClient extends http.BaseClient {
  http.BaseRequest? lastRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    lastRequest = request;
    return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
  }
}

void main() {
  test('API requests include the configurable ngrok warning header', () async {
    final authStorage = AuthStorage();
    final httpClient = _RecordingHttpClient();
    final apiClient = ApiClient(
      authStorage: authStorage,
      httpClient: httpClient,
    );

    await apiClient.post('/test', includeAuth: false);

    expect(
      httpClient.lastRequest!.headers['ngrok-skip-browser-warning'],
      'true',
    );
  });

  test('Models deserialize from JSON', () {
    final learner = LearnerProfile.fromJson({
      'id': 'l-1',
      'name': 'Ana',
      'nativeLanguage': 'Spanish',
      'proficiencyLevel': 'intermediate',
      'interests': ['Travel'],
      'feedbackPreference': 'balanced',
    });
    expect(learner.name, 'Ana');
    expect(learner.targetLanguage, 'en');

    final dashboard = ProgressDashboard.fromJson({
      'activityMeasures': {'totalSessions': 3, 'totalSpeakingMinutes': 15},
      'recurringPatternSummary': 'Articles',
      'strengthSummary': 'Vocabulary',
      'suggestedFocus': 'Past tense',
      'recentTopics': ['Coffee Shop'],
    });
    expect(dashboard.totalSessions, 3);
    expect(dashboard.totalSpeakingMinutes, 15);

    final recap = ConversationRecap.fromJson({
      'sessionId': 's-1',
      'summary': 'Great chat!',
      'strengths': ['Clear'],
      'focusAreas': ['Prepositions'],
      'coachingMoments': [
        {
          'id': 'cm-1',
          'category': 'correction',
          'originalText': 'I go yesterday',
          'suggestedText': 'I went yesterday',
          'explanation': 'Use past tense.',
        },
      ],
    });
    expect(recap.coachingMoments.length, 1);
    expect(recap.coachingMoments.first.suggestedText, 'I went yesterday');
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

    expect(find.text('Naturalness'), findsOneWidget);
    expect(find.text('Try: "I agree"'), findsOneWidget);
    await tester.tap(find.text('Not helpful / Inaccurate'));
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

  test(
    'Failed microphone startup does not mark the turn as recording',
    () async {
      final authStorage = AuthStorage();
      final appState =
          AppState(
              apiClient: ApiClient(authStorage: authStorage),
              authStorage: authStorage,
              audioService: _FailingAudioService(
                StateError('Microphone unavailable'),
              ),
            )
            ..activeSession = const ActiveSessionState(
              sessionId: 'session-1',
              topicOrScenario: 'Introductions',
            );

      await expectLater(appState.startUserTurn(), throwsStateError);

      expect(appState.activeSession!.isUserSpeaking, isFalse);
      expect(appState.isStartingUserTurn, isFalse);
      expect(appState.errorMessage, contains('Microphone unavailable'));
      appState.dispose();
    },
  );

  test('Attached audio is streamed in chunks and ends a turn', () async {
    final authStorage = AuthStorage();
    final wsClient = _RecordingWsClient();
    final appState =
        AppState(
            apiClient: ApiClient(authStorage: authStorage),
            authStorage: authStorage,
            wsClient: wsClient,
            audioService: _FailingAudioService(StateError('Unused')),
          )
          ..activeSession = const ActiveSessionState(
            sessionId: 'session-1',
            topicOrScenario: 'Introductions',
          );
    final audioBytes = Uint8List(64 * 1024 + 1);

    await appState.sendAttachedAudio(audioBytes);

    expect(wsClient.sentChunks.map((chunk) => chunk.length), [64 * 1024, 1]);
    expect(wsClient.didEndTurn, isTrue);
    expect(appState.isSendingAttachedAudio, isFalse);
    appState.dispose();
  });
}
