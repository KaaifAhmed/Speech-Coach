import 'coaching_moment.dart';

enum ConnectionStatus { connecting, connected, reconnecting, error }

/// Ephemeral state for an active live conversation session (NFR-07).
class ActiveSessionState {
  const ActiveSessionState({
    required this.sessionId,
    required this.topicOrScenario,
    this.connectionStatus = ConnectionStatus.connecting,
    this.isUserSpeaking = false,
    this.isAiSpeaking = false,
    this.coachingMoments = const [],
    this.queuedCoachingMoments = const [],
    this.turnHistory = const [],
    this.lastAiReply,
  });

  final String sessionId;
  final String topicOrScenario;
  final ConnectionStatus connectionStatus;
  final bool isUserSpeaking;
  final bool isAiSpeaking;
  final List<CoachingMoment> coachingMoments;
  final List<CoachingMoment> queuedCoachingMoments;

  /// Ephemeral in-memory turn history used for `resync_context` on WS reconnect.
  final List<Map<String, String>> turnHistory;
  final String? lastAiReply;

  ActiveSessionState copyWith({
    ConnectionStatus? connectionStatus,
    bool? isUserSpeaking,
    bool? isAiSpeaking,
    List<CoachingMoment>? coachingMoments,
    List<CoachingMoment>? queuedCoachingMoments,
    List<Map<String, String>>? turnHistory,
    String? lastAiReply,
  }) {
    return ActiveSessionState(
      sessionId: sessionId,
      topicOrScenario: topicOrScenario,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      isUserSpeaking: isUserSpeaking ?? this.isUserSpeaking,
      isAiSpeaking: isAiSpeaking ?? this.isAiSpeaking,
      coachingMoments: coachingMoments ?? this.coachingMoments,
      queuedCoachingMoments:
          queuedCoachingMoments ?? this.queuedCoachingMoments,
      turnHistory: turnHistory ?? this.turnHistory,
      lastAiReply: lastAiReply ?? this.lastAiReply,
    );
  }
}
