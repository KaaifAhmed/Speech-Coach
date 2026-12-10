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
    this.selectedAvatarId = 'avatar_1',
  });

  final String id;
  final String name;
  final String nativeLanguage;
  final String targetLanguage;
  final String proficiencyLevel;
  final List<String> interests;
  final String feedbackPreference;
  final String selectedAvatarId;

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
      selectedAvatarId:
          json['selectedAvatarId']?.toString() ?? 'avatar_1',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'nativeLanguage': nativeLanguage,
        'targetLanguage': targetLanguage,
        'proficiencyLevel': proficiencyLevel,
        'interests': interests,
        'feedbackPreference': feedbackPreference,
        'selectedAvatarId': selectedAvatarId,
      };
}
