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
    return ConversationCompanion(
      state: _mapState(avatarState),
      audioLevel: audioLevel,
      size: 220,
      personality: CompanionPersonality.forAvatar(avatarId),
    );
  }
}
