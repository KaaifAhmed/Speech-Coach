import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/ws_client.dart';
import '../models/active_session_state.dart';
import '../models/coaching_moment.dart';
import '../models/conversation_recap.dart';
import '../models/learner_profile.dart';
import '../models/progress_dashboard.dart';
import '../models/topic_item.dart';
import '../services/audio_service.dart';
import '../services/auth_storage.dart';

/// Root application state matching docs/contracts/client.md.
class AppState extends ChangeNotifier {
  AppState({
    required ApiClient apiClient,
    required AuthStorage authStorage,
    WsClient? wsClient,
    AudioService? audioService,
  }) : _api = apiClient,
       _authStorage = authStorage,
       _ws = wsClient ?? WsClient(),
       _audio = audioService ?? AudioService() {
    _wsSub = _ws.events.listen(_handleWsEvent);
    _wsErrSub = _ws.errors.listen((_) => _setConnectionError());
  }

  final ApiClient _api;
  final AuthStorage _authStorage;
  final WsClient _ws;
  final AudioService _audio;

  StreamSubscription<Map<String, dynamic>>? _wsSub;
  StreamSubscription<Object>? _wsErrSub;

  LearnerProfile? learner;
  ProgressDashboard? dashboard;
  List<TopicItem> topics = const [];
  ActiveSessionState? activeSession;
  ConversationRecap? latestRecap;
  bool isLoading = false;
  bool isStartingUserTurn = false;
  bool isSendingAttachedAudio = false;
  String? errorMessage;

  Future<bool> tryRestoreSession() async {
    final token = await _authStorage.getToken();
    if (token == null || token.isEmpty) return false;
    try {
      await fetchProfile();
      await fetchDashboard();
      return learner != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> createProfile({
    required String name,
    required String nativeLanguage,
    required String proficiencyLevel,
    required List<String> interests,
    required String feedbackPreference,
  }) async {
    _setLoading(true);
    try {
      final res = await _api.post(
        '/api/learners',
        includeAuth: false,
        body: {
          'name': name,
          'nativeLanguage': nativeLanguage,
          'targetLanguage': 'en',
          'proficiencyLevel': proficiencyLevel,
          'interests': interests,
          'feedbackPreference': feedbackPreference,
        },
      ) as Map<String, dynamic>;

      final token = res['token']?.toString() ?? res['access_token']?.toString();
      if (token != null && token.isNotEmpty) {
        await _authStorage.saveToken(token);
      }
      final learnerJson = res['learner'] as Map<String, dynamic>? ?? res;
      learner = LearnerProfile.fromJson(learnerJson);
      errorMessage = null;
      await fetchDashboard();
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchProfile() async {
    final res = await _api.get('/api/profile') as Map<String, dynamic>;
    learner = LearnerProfile.fromJson(res);
    notifyListeners();
  }

  Future<void> updateProfile(Map<String, dynamic> updates) async {
    _setLoading(true);
    try {
      final res = await _api.patch(
        '/api/profile',
        body: updates,
      ) as Map<String, dynamic>;
      learner = LearnerProfile.fromJson(res);
      errorMessage = null;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchDashboard() async {
    final res = await _api.get('/api/dashboard') as Map<String, dynamic>;
    dashboard = ProgressDashboard.fromJson(res);
    notifyListeners();
  }

  Future<void> fetchTopics() async {
    final res = await _api.get('/api/topics');
    final list = res is List
        ? res
        : (res as Map<String, dynamic>)['topics'] as List<dynamic>? ?? [];
    topics = list.map((e) {
      if (e is Map<String, dynamic>) {
        return TopicItem.fromJson(e);
      }
      return TopicItem(id: e.toString(), title: e.toString(), description: '');
    }).toList();
    notifyListeners();
  }

  Future<void> startSession(String topicOrScenario) async {
    _setLoading(true);
    try {
      final res = await _api.post(
        '/api/sessions',
        body: {'topicOrScenario': topicOrScenario},
      ) as Map<String, dynamic>;
      final sessionId =
          res['sessionId']?.toString() ?? res['id']?.toString() ?? '';
      activeSession = ActiveSessionState(
        sessionId: sessionId,
        topicOrScenario: topicOrScenario,
        connectionStatus: ConnectionStatus.connecting,
      );
      latestRecap = null;
      notifyListeners();

      final token = await _authStorage.getToken();
      await _ws.connect(sessionId, jwtToken: token);
      activeSession = activeSession?.copyWith(
        connectionStatus: ConnectionStatus.connected,
      );
      errorMessage = null;
      notifyListeners();
    } catch (e) {
      _setConnectionError();
      errorMessage = e.toString();
      rethrow;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> retryConnection() async {
    final session = activeSession;
    if (session == null) return;
    activeSession = session.copyWith(
      connectionStatus: ConnectionStatus.reconnecting,
    );
    notifyListeners();
    try {
      final token = await _authStorage.getToken();
      await _ws.connect(session.sessionId, jwtToken: token);
      _ws.sendResyncContext(session.turnHistory);
      activeSession = activeSession?.copyWith(
        connectionStatus: ConnectionStatus.connected,
      );
      notifyListeners();
    } catch (_) {
      _setConnectionError();
    }
  }

  Future<void> startUserTurn() async {
    final session = activeSession;
    if (session == null || isStartingUserTurn || session.isUserSpeaking) return;
    isStartingUserTurn = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _audio.startRecording(_ws.sendAudioChunk);
      if (activeSession?.sessionId == session.sessionId) {
        activeSession = activeSession?.copyWith(isUserSpeaking: true);
      } else {
        await _audio.stopRecording();
      }
    } catch (e) {
      errorMessage = 'Could not start microphone recording: $e';
      rethrow;
    } finally {
      isStartingUserTurn = false;
      notifyListeners();
    }
  }

  Future<void> endUserTurn() async {
    final session = activeSession;
    if (session == null || !session.isUserSpeaking) return;
    await _audio.stopRecording();
    final currentSession = activeSession;
    if (currentSession?.sessionId != session.sessionId) return;
    // Flush queued coaching moments once user finishes speaking (FR-07, BR-03).
    activeSession = currentSession!.copyWith(
      isUserSpeaking: false,
      coachingMoments: [
        ...currentSession.coachingMoments,
        ...currentSession.queuedCoachingMoments,
      ],
      queuedCoachingMoments: const [],
    );
    notifyListeners();
    _ws.sendTurnEnd();
  }

  Future<void> sendAttachedAudio(Uint8List bytes) async {
    final session = activeSession;
    if (session == null) {
      throw StateError('No active session.');
    }
    if (session.isUserSpeaking ||
        isStartingUserTurn ||
        isSendingAttachedAudio) {
      throw StateError('Finish the current turn before attaching audio.');
    }
    if (!_ws.isConnected) {
      throw StateError('Connect to the conversation before attaching audio.');
    }
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'Audio file is empty.');
    }

    isSendingAttachedAudio = true;
    errorMessage = null;
    notifyListeners();
    try {
      const chunkSize = 64 * 1024;
      for (var offset = 0; offset < bytes.length; offset += chunkSize) {
        final end = offset + chunkSize < bytes.length
            ? offset + chunkSize
            : bytes.length;
        _ws.sendAudioChunk(Uint8List.sublistView(bytes, offset, end));
      }
      _ws.sendTurnEnd();
    } catch (e) {
      errorMessage = 'Could not send attached audio: $e';
      rethrow;
    } finally {
      isSendingAttachedAudio = false;
      notifyListeners();
    }
  }

  Future<ConversationRecap> endSession() async {
    final session = activeSession;
    if (session == null) {
      throw StateError('No active session.');
    }
    _setLoading(true);
    try {
      await _audio.stopRecording();
      await _ws.disconnect();
      final res = await _api.post(
        '/api/sessions/${session.sessionId}/end',
      ) as Map<String, dynamic>;
      final recap = ConversationRecap.fromJson(res);
      latestRecap = recap;
      // Discard ephemeral in-memory session state (NFR-07).
      activeSession = null;
      await fetchDashboard();
      return recap;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> flagFeedback({
    required String targetType, // "coaching_moment" | "recap"
    required String targetId,
    String reason = 'Not helpful / Inaccurate',
  }) async {
    await _api.post(
      '/api/feedback-flags',
      body: {'targetType': targetType, 'targetId': targetId, 'reason': reason},
    );
    if (targetType == 'recap' && latestRecap?.sessionId == targetId) {
      latestRecap = latestRecap?.copyWith(isFlagged: true);
    } else if (targetType == 'coaching_moment') {
      if (activeSession != null) {
        activeSession = activeSession!.copyWith(
          coachingMoments: activeSession!.coachingMoments
              .map((m) => m.id == targetId ? m.copyWith(isFlagged: true) : m)
              .toList(),
        );
      }
      if (latestRecap != null) {
        latestRecap = ConversationRecap(
          sessionId: latestRecap!.sessionId,
          summary: latestRecap!.summary,
          strengths: latestRecap!.strengths,
          focusAreas: latestRecap!.focusAreas,
          isFlagged: latestRecap!.isFlagged,
          coachingMoments: latestRecap!.coachingMoments
              .map((m) => m.id == targetId ? m.copyWith(isFlagged: true) : m)
              .toList(),
        );
      }
    }
    notifyListeners();
  }

  void _handleWsEvent(Map<String, dynamic> event) {
    final session = activeSession;
    if (session == null) return;
    final type = event['type']?.toString();

    switch (type) {
      case 'ai_response':
        final replyText = event['text']?.toString() ?? '';
        final audioB64 = event['audioBase64']?.toString() ?? '';
        final updatedHistory = [...session.turnHistory];
        if (replyText.isNotEmpty) {
          updatedHistory.add({'role': 'ai', 'text': replyText});
        }
        final audioBytes = audioB64.isNotEmpty
            ? base64Decode(audioB64)
            : Uint8List(0);
        activeSession = session.copyWith(
          lastAiReply: replyText,
          turnHistory: updatedHistory,
          isAiSpeaking: audioBytes.isNotEmpty,
        );
        notifyListeners();
        if (audioBytes.isNotEmpty) {
          _audio.playBytes(audioBytes).whenComplete(() {
            if (activeSession != null) {
              activeSession = activeSession!.copyWith(isAiSpeaking: false);
              notifyListeners();
            }
          });
        }
        break;
      case 'error':
        errorMessage = event['message']?.toString() ?? 'WebSocket error';
        notifyListeners();
        break;
      case 'coaching_moment':
        final momentJson =
          event['moment'] as Map<String, dynamic>? ??
            event['coachingMoment'] as Map<String, dynamic>? ??
            event;
        final moment = CoachingMoment.fromJson(momentJson);
        if (session.isUserSpeaking) {
          // Queue until user finishes speaking (FR-07, BR-03).
          activeSession = session.copyWith(
            queuedCoachingMoments: [...session.queuedCoachingMoments, moment],
          );
        } else {
          activeSession = session.copyWith(
            coachingMoments: [...session.coachingMoments, moment],
          );
        }
        notifyListeners();
        break;
      case 'ws_closed':
        if (activeSession != null) {
          _setConnectionError();
        }
        break;
    }
  }

  void _setConnectionError() {
    if (activeSession == null) return;
    activeSession = activeSession!.copyWith(
      connectionStatus: ConnectionStatus.error,
    );
    notifyListeners();
  }

  void _setLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _wsErrSub?.cancel();
    _ws.dispose();
    _audio.dispose();
    super.dispose();
  }
}
