import 'package:flutter/material.dart';
import '../../models/active_session_state.dart';

/// Interactive animated AI avatar reacting to conversational state.
class AiAvatarWidget extends StatelessWidget {
  const AiAvatarWidget({
    super.key,
    required this.avatarId,
    required this.avatarState,
  });

  final String avatarId;
  final AvatarState avatarState;

  static const Map<String, ({String name, IconData icon, Color color})>
      avatars = {
    'avatar_1': (
      name: 'Alex',
      icon: Icons.face_retouching_natural,
      color: Color(0xFF2563EB),
    ),
    'avatar_2': (
      name: 'Maya',
      icon: Icons.support_agent,
      color: Color(0xFF7C3AED),
    ),
    'avatar_3': (
      name: 'Sam',
      icon: Icons.record_voice_over,
      color: Color(0xFF059669),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final config = avatars[avatarId] ?? avatars['avatar_1']!;
    final isActive = avatarState != AvatarState.idle;
    final statusLabel = switch (avatarState) {
      AvatarState.idle => '${config.name} is ready',
      AvatarState.greeting => '${config.name} is greeting you...',
      AvatarState.listening => '${config.name} is listening...',
      AvatarState.speaking => '${config.name} is speaking...',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          padding: EdgeInsets.all(isActive ? 10 : 4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: config.color.withValues(alpha: isActive ? 0.18 : 0.06),
            border: Border.all(
              color: config.color.withValues(alpha: isActive ? 0.7 : 0.25),
              width: isActive ? 3 : 1.5,
            ),
          ),
          child: CircleAvatar(
            radius: 40,
            backgroundColor: config.color,
            child: Icon(config.icon, size: 40, color: Colors.white),
          ),
        ),
        const SizedBox(height: 8),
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
