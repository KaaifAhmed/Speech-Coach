/// Visual and animation personality for each TalkingBud companion.
class CompanionPersonality {
  const CompanionPersonality({
    required this.name,
    required this.primaryRadiusFactor,
    required this.secondaryRadiusFactor,
    required this.spreadFactor,
    required this.wobbleFactor,
    required this.cycleDurationMs,
    this.primaryOnTop = true,
  });

  final String name;
  final double primaryRadiusFactor;
  final double secondaryRadiusFactor;
  final double spreadFactor;
  final double wobbleFactor;
  final int cycleDurationMs;
  final bool primaryOnTop;

  /// Alex — The Balanced Companion (60% Forest Teal, 40% Soft Sage).
  static const alex = CompanionPersonality(
    name: 'Alex',
    primaryRadiusFactor: 1.0,
    secondaryRadiusFactor: 0.88,
    spreadFactor: 0.24,
    wobbleFactor: 1.0,
    cycleDurationMs: 3000,
    primaryOnTop: true,
  );

  /// Emma — The Warm Companion (40% Forest Teal, 60% Soft Sage).
  static const emma = CompanionPersonality(
    name: 'Emma',
    primaryRadiusFactor: 0.84,
    secondaryRadiusFactor: 1.02,
    spreadFactor: 0.28,
    wobbleFactor: 1.15,
    cycleDurationMs: 3200,
    primaryOnTop: false,
  );

  /// Jordan — The Thoughtful Companion (70% Forest Teal, 30% Soft Sage).
  static const jordan = CompanionPersonality(
    name: 'Jordan',
    primaryRadiusFactor: 1.04,
    secondaryRadiusFactor: 0.72,
    spreadFactor: 0.20,
    wobbleFactor: 0.85,
    cycleDurationMs: 2800,
    primaryOnTop: true,
  );

  static CompanionPersonality forAvatar(String avatarId) {
    return switch (avatarId) {
      'avatar_2' => emma,
      'avatar_3' => jordan,
      _ => alex,
    };
  }
}
