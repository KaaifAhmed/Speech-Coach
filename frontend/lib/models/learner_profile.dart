/// Learner profile model matching the Profile Module contract.
class LearnerProfile {
  const LearnerProfile({
    required this.id,
    required this.name,
    required this.nativeLanguage,
    this.targetLanguage = 'en',
    required this.proficiencyLevel,
    required this.interests,
    required this.feedbackPreference,
  });

  final String id;
  final String name;
  final String nativeLanguage;
  final String targetLanguage;
  final String proficiencyLevel;
  final List<String> interests;
  final String feedbackPreference;

  factory LearnerProfile.fromJson(Map<String, dynamic> json) {
    return LearnerProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      nativeLanguage: json['nativeLanguage']?.toString() ?? '',
      targetLanguage: json['targetLanguage']?.toString() ?? 'en',
      proficiencyLevel: json['proficiencyLevel']?.toString() ?? 'intermediate',
      interests: (json['interests'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      feedbackPreference:
          json['feedbackPreference']?.toString() ?? 'balanced',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'nativeLanguage': nativeLanguage,
        'targetLanguage': targetLanguage,
        'proficiencyLevel': proficiencyLevel,
        'interests': interests,
        'feedbackPreference': feedbackPreference,
      };
}
