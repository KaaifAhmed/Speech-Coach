import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/ws_client.dart';
import '../models/active_session_state.dart';
import '../models/coaching_moment.dart';
import '../models/conversation_session_summary.dart';
import '../models/conversation_recap.dart';
import '../models/learner_profile.dart';
import '../models/progress_dashboard.dart';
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
  final BytesBuilder _streamedAiAudio = BytesBuilder(copy: false);

  LearnerProfile? learner;
  ProgressDashboard? dashboard;
  List<ConversationSessionSummary> sessions = [];
  String? sessionsErrorMessage;
  ActiveSessionState? activeSession;
  ConversationRecap? latestRecap;
  bool isLoading = false;
  bool isStartingUserTurn = false;
  bool isSendingAttachedAudio = false;
  String? errorMessage;
  Uint8List? _lastAiAudioBytes;

  bool get canReplayLastAiAudio =>
      _lastAiAudioBytes != null &&
      _lastAiAudioBytes!.isNotEmpty &&
      !(activeSession?.isUserSpeaking ?? false);

  Future<void> replayLastAiAudio() async {
    final bytes = _lastAiAudioBytes;
    final session = activeSession;
    if (bytes == null || bytes.isEmpty || session == null) return;
    activeSession = session.copyWith(
      isAiSpeaking: true,
      avatarState: AvatarState.speaking,
    );
    notifyListeners();
    try {
      await _audio.playBytes(bytes);
    } finally {
      if (activeSession != null) {
        activeSession = activeSession!.copyWith(
          isAiSpeaking: false,
          avatarState: AvatarState.idle,
        );
        notifyListeners();
      }
    }
  }

  String get selectedAvatarId => learner?.selectedAvatarId ?? 'avatar_1';
  ValueListenable<double> get audioLevel => _audio.audioLevel;

  CoachingMoment? get activeUnacknowledgedCoaching {
    final moments = activeSession?.coachingMoments;
    if (moments == null) return null;
    for (var i = moments.length - 1; i >= 0; i--) {
      if (!moments[i].isAcknowledged) return moments[i];
    }
    return null;
  }

  bool get hasUnreadCoaching =>
      activeSession?.coachingMoments.any((m) => !m.isAcknowledged) ?? false;

  void acknowledgeCoachingMoment(String id) {
    final session = activeSession;
    if (session == null) return;
    activeSession = session.copyWith(
      coachingMoments: session.coachingMoments
          .map((m) => m.id == id ? m.copyWith(isAcknowledged: true) : m)
          .toList(),
    );
    notifyListeners();
  }

  Future<bool> tryRestoreSession() async {
    final token = await _authStorage.getToken();
    if (token == null || token.isEmpty) return false;
    try {
      await fetchProfile();
      await fetchDashboard();
      await fetchSessions();
      return learner != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> logout() async {
    await _authStorage.clearToken();
    await _audio.stopRecording();
    await _ws.disconnect();

    learner = null;
    dashboard = null;
    sessions = [];
    sessionsErrorMessage = null;
    activeSession = null;
    latestRecap = null;
    _streamedAiAudio.clear();
    errorMessage = null;
    isStartingUserTurn = false;
    isSendingAttachedAudio = false;
    notifyListeners();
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

  Future<void> fetchSessions() async {
    try {
      final res = await _api.get('/api/sessions') as List<dynamic>;
      sessions = res
          .whereType<Map<String, dynamic>>()
          .map(ConversationSessionSummary.fromJson)
          .toList();
      sessionsErrorMessage = null;
    } catch (e) {
      sessionsErrorMessage = 'Could not load previous conversations: $e';
    }
    notifyListeners();
  }

  Future<ConversationRecap> fetchSessionRecap(String sessionId) async {
    _setLoading(true);
    try {
      final res = await _api.get(
        '/api/sessions/$sessionId/recap',
      ) as Map<String, dynamic>;
      final recap = ConversationRecap.fromJson(res);
      latestRecap = recap;
      return recap;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> startSession() async {
    _setLoading(true);
    try {
      _streamedAiAudio.clear();
      final res = await _api.post('/api/sessions') as Map<String, dynamic>;
      final sessionJson = res['session'] as Map<String, dynamic>? ?? res;
      final sessionId =
          sessionJson['id']?.toString() ??
          sessionJson['sessionId']?.toString() ??
          '';
      final topic =
          sessionJson['topicOrScenario']?.toString() ?? 'Open conversation';
      final sessionSummary = ConversationSessionSummary.fromJson(sessionJson);
      sessions = [
        sessionSummary,
        ...sessions
            .where((session) => session.id != sessionSummary.id)
            .map(
              (session) => session.status == 'active'
                  ? session.copyWith(status: 'completed')
                  : session,
            ),
      ];
      sessionsErrorMessage = null;
      final greetingText = res['greetingText']?.toString() ?? '';
      final greetingAudioB64 = res['greetingAudioBase64']?.toString() ?? '';

      activeSession = ActiveSessionState(
        sessionId: sessionId,
        topicOrScenario: topic,
        avatarState: greetingAudioB64.isNotEmpty
            ? AvatarState.greeting
            : AvatarState.idle,
        connectionStatus: ConnectionStatus.connecting,
        isAiSpeaking: greetingAudioB64.isNotEmpty,
        liveTranscript: greetingText.isNotEmpty
            ? [TranscriptEntry(role: 'ai', text: greetingText)]
            : const [],
        turnHistory: greetingText.isNotEmpty
            ? [
                {'role': 'ai', 'text': greetingText},
              ]
            : const [],
        lastAiReply: greetingText.isNotEmpty ? greetingText : null,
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

      if (greetingAudioB64.isNotEmpty) {
        final bytes = base64Decode(greetingAudioB64);
        unawaited(_playAiAudio(bytes, sessionId));
      }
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
    if (session == null ||
        isStartingUserTurn ||
        isSendingAttachedAudio ||
        session.isUserSpeaking ||
        session.isAiSpeaking) {
      return;
    }
    isStartingUserTurn = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _audio.startRecording(_ws.sendAudioChunk);
      if (activeSession?.sessionId == session.sessionId) {
        activeSession = activeSession?.copyWith(
          isUserSpeaking: true,
          avatarState: AvatarState.listening,
        );
      } else {
        await _audio.stopRecording();
      }
    } catch (e) {
      if (activeSession?.sessionId == session.sessionId) {
        activeSession = activeSession?.copyWith(
          avatarState: AvatarState.idle,
          isUserSpeaking: false,
        );
      }
      errorMessage = 'Could not start microphone recording: $e';
      rethrow;
    } finally {
      isStartingUserTurn = false;
      notifyListeners();
    }
  }

  void nudgeUser() {
    final session = activeSession;
    if (session == null ||
        session.connectionStatus != ConnectionStatus.connected ||
        session.isUserSpeaking ||
        session.isAiSpeaking ||
        isStartingUserTurn ||
        isSendingAttachedAudio ||
        !_ws.isConnected) {
      return;
    }
    activeSession = session.copyWith(
      isAiSpeaking: true,
      avatarState: AvatarState.processing,
    );
    notifyListeners();
    try {
      _ws.sendUserNudge();
    } catch (e) {
      activeSession = activeSession?.copyWith(
        isAiSpeaking: false,
        avatarState: AvatarState.idle,
      );
      errorMessage = 'Could not request a conversation nudge: $e';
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
      isAiSpeaking: true,
      avatarState: AvatarState.processing,
      coachingMoments: [
        ...currentSession.coachingMoments,
        ...currentSession.queuedCoachingMoments,
      ],
      queuedCoachingMoments: const [],
    );
    notifyListeners();
    try {
      _ws.sendTurnEnd();
    } catch (e) {
      if (activeSession?.sessionId == session.sessionId) {
        activeSession = activeSession?.copyWith(
          isAiSpeaking: false,
          avatarState: AvatarState.idle,
        );
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> sendAttachedAudio(Uint8List bytes) async {
    final session = activeSession;
    if (session == null) {
      throw StateError('No active session.');
    }
    if (session.isUserSpeaking ||
        session.isAiSpeaking ||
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
    activeSession = session.copyWith(
      isAiSpeaking: true,
      avatarState: AvatarState.processing,
    );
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
      if (activeSession?.sessionId == session.sessionId) {
        activeSession = activeSession?.copyWith(
          isAiSpeaking: false,
          avatarState: AvatarState.idle,
        );
      }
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
      sessions = sessions
          .map(
            (item) => item.id == session.sessionId
                ? ConversationSessionSummary(
                    id: item.id,
                    startedAt: item.startedAt,
                    status: 'completed',
                  )
                : item,
          )
          .toList();
      await fetchDashboard();
      await fetchSessions();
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
      case 'user_transcript':
        final transcriptText = event['text']?.toString() ?? '';
        if (transcriptText.isEmpty) return;
        activeSession = session.copyWith(
          liveTranscript: [
            ...session.liveTranscript,
            TranscriptEntry(role: 'learner', text: transcriptText),
          ],
        );
        notifyListeners();
        break;
      case 'ai_response':
        final replyText = event['text']?.toString() ?? '';
        final audioB64 = event['audioBase64']?.toString() ?? '';
        final audioStreamComplete = event['audioStreamComplete'] == true;
        final streamedPcm = audioStreamComplete
            ? _streamedAiAudio.takeBytes()
            : Uint8List(0);
        final updatedHistory = [...session.turnHistory];
        final updatedTranscript = [...session.liveTranscript];
        if (replyText.isNotEmpty) {
          updatedHistory.add({'role': 'ai', 'text': replyText});
          updatedTranscript.add(TranscriptEntry(role: 'ai', text: replyText));
        }
        final audioBytes = audioB64.isNotEmpty
            ? base64Decode(audioB64)
            : Uint8List(0);
        final playbackAudio = audioBytes.isNotEmpty
            ? audioBytes
            : streamedPcm.isNotEmpty
            ? _audio.wavFromPcm16Mono(streamedPcm)
            : null;
        final hasAiAudio = audioBytes.isNotEmpty || streamedPcm.isNotEmpty;
        activeSession = session.copyWith(
          lastAiReply: replyText,
          turnHistory: updatedHistory,
          liveTranscript: updatedTranscript,
          isAiSpeaking: audioStreamComplete
              ? streamedPcm.isNotEmpty || audioBytes.isNotEmpty
              : audioBytes.isNotEmpty,
          avatarState: hasAiAudio
              ? AvatarState.processing
              : replyText.isNotEmpty || audioStreamComplete
              ? AvatarState.idle
              : session.avatarState,
        );
        if (audioBytes.isNotEmpty) {
          errorMessage = null;
        }
        notifyListeners();
        if (audioBytes.isNotEmpty) {
          unawaited(_playAiAudio(audioBytes, session.sessionId));
        } else if (streamedPcm.isNotEmpty) {
          unawaited(_playAiAudio(playbackAudio!, session.sessionId));
        } else if (audioStreamComplete) {
          unawaited(_finishAiAudioStream(session.sessionId));
        }
        break;
      case 'ai_audio_chunk':
        final pcmB64 = event['pcmBase64']?.toString() ?? '';
        if (pcmB64.isEmpty) return;
        final chunk = base64Decode(pcmB64);
        _streamedAiAudio.add(chunk);
        unawaited(
          _audio.appendLivePcmChunk(
            chunk,
            onPlaybackStarted: () {
              if (activeSession?.sessionId != session.sessionId) return;
              activeSession = activeSession?.copyWith(
                isAiSpeaking: true,
                avatarState: AvatarState.speaking,
              );
              notifyListeners();
            },
          ),
        );
        activeSession = session.copyWith(
          isAiSpeaking: true,
          avatarState: AvatarState.speaking,
        );
        notifyListeners();
        break;
      case 'ai_audio_reset':
        _streamedAiAudio.clear();
        _audio.resetLivePcmStream();
        unawaited(_audio.stopPlayback());
        activeSession = session.copyWith(
          isAiSpeaking: true,
          avatarState: AvatarState.processing,
        );
        notifyListeners();
        break;
      case 'error':
        errorMessage = event['message']?.toString() ?? 'WebSocket error';
        activeSession = session.copyWith(
          isAiSpeaking: false,
          avatarState: AvatarState.idle,
        );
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
          activeSession = activeSession!.copyWith(
            isAiSpeaking: false,
            avatarState: AvatarState.idle,
          );
          _setConnectionError();
        }
        break;
    }
  }

  Future<void> _playAiAudio(Uint8List bytes, String sessionId) async {
    _lastAiAudioBytes = bytes;
    try {
      await _audio.playBytes(
        bytes,
        onPlaybackStarted: () {
          if (activeSession?.sessionId != sessionId) return;
          activeSession = activeSession?.copyWith(
            avatarState: AvatarState.speaking,
          );
          notifyListeners();
        },
      );
    } catch (e) {
      if (activeSession?.sessionId == sessionId) {
        errorMessage = 'Could not play AI audio: $e';
      }
    } finally {
      _finishAiSpeakingState(sessionId);
    }
  }

  Future<void> _finishAiAudioStream(String sessionId) async {
    await _audio.waitForPlayback();
    _finishAiSpeakingState(sessionId);
  }

  void _finishAiSpeakingState(String sessionId) {
    if (activeSession?.sessionId != sessionId) return;
    final current = activeSession!;
    activeSession = current.copyWith(
      isAiSpeaking: false,
      avatarState: AvatarState.idle,
    );
    notifyListeners();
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

  void clearErrorMessage() {
    errorMessage = null;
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
