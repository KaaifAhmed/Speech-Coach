/// Session metadata returned by GET /api/sessions.
class ConversationSessionSummary {
  const ConversationSessionSummary({
    required this.id,
    required this.startedAt,
    required this.status,
  });

  final String id;
  final DateTime startedAt;
  final String status;

  factory ConversationSessionSummary.fromJson(Map<String, dynamic> json) {
    return ConversationSessionSummary(
      id: json['id']?.toString() ?? '',
      startedAt: DateTime.parse(json['startedAt'].toString()),
      status: json['status']?.toString() ?? '',
    );
  }

  ConversationSessionSummary copyWith({String? status}) {
    return ConversationSessionSummary(
      id: id,
      startedAt: startedAt,
      status: status ?? this.status,
    );
  }
}
