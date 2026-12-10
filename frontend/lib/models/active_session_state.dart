import 'coaching_moment.dart';

enum ConnectionStatus { connecting, connected, reconnecting, error }

enum AvatarState { idle, greeting, listening, speaking }

/// A single entry in the live real-time transcription box.
class TranscriptEntry {
  const TranscriptEntry({
    required this.role,
    required this.text,
  });

  final String role; // 'learner' | 'ai'
  final String text;
}

/// Ephemeral state for an active live conversation session.
class ActiveSessionState {
  const ActiveSessionState({
    required this.sessionId,
    this.topicOrScenario = 'Open conversation',
    this.avatarState = AvatarState.idle,
    this.connectionStatus = ConnectionStatus.connecting,
    this.isUserSpeaking = false,
    this.isAiSpeaking = false,
    this.coachingMoments = const [],
    this.queuedCoachingMoments = const [],
    this.turnHistory = const [],
    this.liveTranscript = const [],
    this.lastAiReply,
  });

  final String sessionId;
  final String topicOrScenario;
  final AvatarState avatarState;
  final ConnectionStatus connectionStatus;
  final bool isUserSpeaking;
  final bool isAiSpeaking;
  final List<CoachingMoment> coachingMoments;
  final List<CoachingMoment> queuedCoachingMoments;

  /// Ephemeral in-memory turn history used for `resync_context` on WS reconnect.
  final List<Map<String, String>> turnHistory;

  /// Live transcript entries for the bottom transcription box.
  final List<TranscriptEntry> liveTranscript;
  final String? lastAiReply;

  ActiveSessionState copyWith({
    AvatarState? avatarState,
    ConnectionStatus? connectionStatus,
    bool? isUserSpeaking,
    bool? isAiSpeaking,
    List<CoachingMoment>? coachingMoments,
    List<CoachingMoment>? queuedCoachingMoments,
    List<Map<String, String>>? turnHistory,
    List<TranscriptEntry>? liveTranscript,
    String? lastAiReply,
  }) {
    return ActiveSessionState(
      sessionId: sessionId,
      topicOrScenario: topicOrScenario,
      avatarState: avatarState ?? this.avatarState,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      isUserSpeaking: isUserSpeaking ?? this.isUserSpeaking,
      isAiSpeaking: isAiSpeaking ?? this.isAiSpeaking,
      coachingMoments: coachingMoments ?? this.coachingMoments,
      queuedCoachingMoments:
          queuedCoachingMoments ?? this.queuedCoachingMoments,
      turnHistory: turnHistory ?? this.turnHistory,
      liveTranscript: liveTranscript ?? this.liveTranscript,
      lastAiReply: lastAiReply ?? this.lastAiReply,
    );
  }
}
