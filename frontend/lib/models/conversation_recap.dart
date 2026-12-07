import 'coaching_moment.dart';

/// Post-session recap returned by POST /api/sessions/{id}/end or GET /api/sessions/{id}/recap.
class ConversationRecap {
  const ConversationRecap({
    required this.sessionId,
    required this.summary,
    required this.strengths,
    required this.focusAreas,
    required this.coachingMoments,
    this.isFlagged = false,
  });

  final String sessionId;
  final String summary;
  final List<String> strengths;
  final List<String> focusAreas;
  final List<CoachingMoment> coachingMoments;
  final bool isFlagged;

  factory ConversationRecap.fromJson(Map<String, dynamic> json) {
    final positive = json['positiveObservation']?.toString() ?? '';
    final improvements =
        (json['selectedImprovementSummaries'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
    final nextFocus = json['nextFocus']?.toString() ?? '';

    return ConversationRecap(
      sessionId: json['sessionId']?.toString() ?? '',
      summary: json['summary']?.toString() ??
          (positive.isNotEmpty ? positive : 'Session completed.'),
      strengths: json['strengths'] != null
          ? (json['strengths'] as List<dynamic>)
              .map((e) => e.toString())
              .toList()
          : (positive.isNotEmpty ? [positive] : const []),
      focusAreas: json['focusAreas'] != null
          ? (json['focusAreas'] as List<dynamic>)
              .map((e) => e.toString())
              .toList()
          : [
              ...improvements,
              if (nextFocus.isNotEmpty) 'Next focus: $nextFocus',
            ],
      coachingMoments: (json['coachingMoments'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(CoachingMoment.fromJson)
          .toList(),
    );
  }

  ConversationRecap copyWith({bool? isFlagged}) {
    return ConversationRecap(
      sessionId: sessionId,
      summary: summary,
      strengths: strengths,
      focusAreas: focusAreas,
      coachingMoments: coachingMoments,
      isFlagged: isFlagged ?? this.isFlagged,
    );
  }
}
