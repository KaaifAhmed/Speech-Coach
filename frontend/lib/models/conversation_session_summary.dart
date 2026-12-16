/// Session metadata returned by GET /api/sessions.
class ConversationSessionSummary {
  const ConversationSessionSummary({
    required this.id,
    this.title,
    required this.startedAt,
    required this.status,
  });

  final String id;
  final String? title;
  final DateTime startedAt;
  final String status;

  factory ConversationSessionSummary.fromJson(Map<String, dynamic> json) {
    return ConversationSessionSummary(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString(),
      startedAt: DateTime.parse(json['startedAt'].toString()),
      status: json['status']?.toString() ?? '',
    );
  }

  ConversationSessionSummary copyWith({String? status, String? title}) {
    return ConversationSessionSummary(
      id: id,
      title: title ?? this.title,
      startedAt: startedAt,
      status: status ?? this.status,
    );
  }
}
