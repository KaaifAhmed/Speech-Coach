import 'companion_state.dart';

/// Abstraction connecting conversation state and normalized audio amplitude.
class CompanionAnimationData {
  const CompanionAnimationData({
    required this.state,
    double audioLevel = 0.0,
  }) : audioLevel = audioLevel < 0.0
            ? 0.0
            : (audioLevel > 1.0 ? 1.0 : audioLevel);

  final ConversationState state;
  final double audioLevel;
}
