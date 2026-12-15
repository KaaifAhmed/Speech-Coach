import 'package:flutter/material.dart';
import '../../models/active_session_state.dart';
import '../../shared/widgets/companion/companion_personality.dart';
import '../../shared/widgets/companion/companion_state.dart';
import '../../shared/widgets/companion/conversation_companion.dart';

/// Displays the animated TalkingBud companion orb and partner status label.
class AiAvatarWidget extends StatelessWidget {
  const AiAvatarWidget({
    super.key,
    required this.avatarId,
    required this.avatarState,
    this.audioLevel = 0.0,
  });

  final String avatarId;
  final AvatarState avatarState;
  final double audioLevel;

  static const Map<String, ({String name, IconData icon, Color color})>
      avatars = {
    'avatar_1': (
      name: 'Alex',
      icon: Icons.face_retouching_natural,
      color: Color(0xFF245D56),
    ),
    'avatar_2': (
      name: 'Emma',
      icon: Icons.support_agent,
      color: Color(0xFF245D56),
    ),
    'avatar_3': (
      name: 'Jordan',
      icon: Icons.record_voice_over,
      color: Color(0xFF245D56),
    ),
  };

  ConversationState _mapState(AvatarState state) {
    return switch (state) {
      AvatarState.idle => ConversationState.idle,
      AvatarState.greeting => ConversationState.speaking,
      AvatarState.listening => ConversationState.listening,
      AvatarState.processing => ConversationState.thinking,
      AvatarState.speaking => ConversationState.speaking,
    };
  }

  @override
  Widget build(BuildContext context) {
    final config = avatars[avatarId] ?? avatars['avatar_1']!;
    final statusLabel = switch (avatarState) {
      AvatarState.idle => '${config.name} is ready',
      AvatarState.greeting => '${config.name} is greeting you...',
      AvatarState.listening => '${config.name} is listening...',
      AvatarState.processing => '${config.name} is thinking...',
      AvatarState.speaking => '${config.name} is speaking...',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConversationCompanion(
          state: _mapState(avatarState),
          audioLevel: audioLevel,
          size: 180,
          personality: CompanionPersonality.forAvatar(avatarId),
        ),
        const SizedBox(height: 12),
        Text(
          statusLabel,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
