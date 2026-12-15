/// In-conversation coaching moment delivered after passing the Coaching Filter.
class CoachingMoment {
  const CoachingMoment({
    required this.id,
    required this.category,
    required this.originalText,
    required this.suggestedText,
    required this.explanation,
    this.isFlagged = false,
    this.isAcknowledged = false,
  });

  final String id;
  final String category; // e.g., "correction" | "naturalness"
  final String originalText;
  final String suggestedText;
  final String explanation;
  final bool isFlagged;
  final bool isAcknowledged;

  factory CoachingMoment.fromJson(Map<String, dynamic> json) {
    return CoachingMoment(
      id: json['id']?.toString() ?? '',
        category: json['category']?.toString() ??
          json['guidanceType']?.toString() ??
          'correction',
      originalText: (json['originalText'] ?? json['original_text'])?.toString() ?? '',
      suggestedText: (json['suggestedText'] ?? json['suggested_text'])?.toString() ?? '',
      explanation: (json['explanation'] ?? json['guidanceSummary'])?.toString() ?? '',
    );
  }

  CoachingMoment copyWith({bool? isFlagged, bool? isAcknowledged}) {
    return CoachingMoment(
      id: id,
      category: category,
      originalText: originalText,
      suggestedText: suggestedText,
      explanation: explanation,
      isFlagged: isFlagged ?? this.isFlagged,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
    );
  }
}
