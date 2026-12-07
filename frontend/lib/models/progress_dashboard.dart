/// Progress dashboard model returned by GET /api/dashboard.
class ProgressDashboard {
  const ProgressDashboard({
    required this.totalSessions,
    required this.totalSpeakingMinutes,
    required this.recurringPatternSummary,
    required this.strengthSummary,
    required this.suggestedFocus,
    required this.recentTopics,
  });

  final int totalSessions;
  final int totalSpeakingMinutes;
  final String recurringPatternSummary;
  final String strengthSummary;
  final String suggestedFocus;
  final List<String> recentTopics;

  factory ProgressDashboard.fromJson(Map<String, dynamic> json) {
    final progress = json['progress'] as Map<String, dynamic>? ?? json;
    final activity =
        progress['activityMeasures'] as Map<String, dynamic>? ?? {};
    final rawPatterns = progress['recurringPatternSummary'];
    String patternText;
    if (rawPatterns is List) {
      if (rawPatterns.isEmpty) {
        patternText = 'No recurring patterns yet.';
      } else {
        patternText = rawPatterns
            .whereType<Map<String, dynamic>>()
            .map((p) => '${p['feedbackArea']}: ${p['trendContext'] ?? p['count']}')
            .join('\n');
      }
    } else {
      patternText = rawPatterns?.toString() ?? 'No patterns yet.';
    }

    return ProgressDashboard(
      totalSessions: (activity['totalSessions'] as num?)?.toInt() ??
          (progress['totalSessions'] as num?)?.toInt() ??
          0,
      totalSpeakingMinutes:
          (activity['totalMinutes'] as num?)?.toInt() ??
              (activity['totalSpeakingMinutes'] as num?)?.toInt() ??
              (progress['totalMinutes'] as num?)?.toInt() ??
              (progress['totalSpeakingMinutes'] as num?)?.toInt() ??
              0,
      recurringPatternSummary: patternText,
      strengthSummary:
          progress['strengthSummary']?.toString() ?? 'Keep practicing!',
      suggestedFocus:
          progress['suggestedFocus']?.toString() ?? 'Everyday conversation',
      recentTopics: (json['recentTopics'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}
