import 'package:flutter/material.dart';

import '../../models/active_session_state.dart';

/// Interactive animated AI avatar reacting to conversational state.
class AiAvatarWidget extends StatefulWidget {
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
  State<AiAvatarWidget> createState() => _AiAvatarWidgetState();
}

class _AiAvatarWidgetState extends State<AiAvatarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: _durationFor(widget.avatarState),
    );
    _updateAnimation();
  }

  @override
  void didUpdateWidget(covariant AiAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarState != widget.avatarState) {
      _updateAnimation();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Duration _durationFor(AvatarState state) => switch (state) {
    AvatarState.idle => const Duration(milliseconds: 1000),
    AvatarState.greeting => const Duration(milliseconds: 1700),
    AvatarState.listening => const Duration(milliseconds: 1500),
    AvatarState.processing => const Duration(milliseconds: 1100),
    AvatarState.speaking => const Duration(milliseconds: 700),
  };

  void _updateAnimation() {
    final state = widget.avatarState;
    if (state == AvatarState.idle) {
      _animationController
        ..stop()
        ..value = 0;
      return;
    }

    _animationController.duration = _durationFor(state);
    _animationController.repeat(reverse: state != AvatarState.processing);
  }

  @override
  Widget build(BuildContext context) {
    final config =
        AiAvatarWidget.avatars[widget.avatarId] ??
        AiAvatarWidget.avatars['avatar_1']!;
    final isActive = widget.avatarState != AvatarState.idle;
    final statusLabel = switch (widget.avatarState) {
      AvatarState.idle => '${config.name} is ready',
      AvatarState.greeting => '${config.name} is greeting you...',
      AvatarState.listening => '${config.name} is listening...',
      AvatarState.processing => '${config.name} is thinking...',
      AvatarState.speaking => '${config.name} is speaking...',
    };
    final isProcessing = widget.avatarState == AvatarState.processing;
    final pulseAmount = switch (widget.avatarState) {
      AvatarState.greeting => 0.025,
      AvatarState.listening => 0.045,
      AvatarState.speaking => 0.07,
      AvatarState.idle || AvatarState.processing => 0.0,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: statusLabel,
          child: AnimatedBuilder(
            animation: _animationController,
            child: CircleAvatar(
              radius: 58,
              backgroundColor: config.color,
              child: Icon(config.icon, size: 52, color: Colors.white),
            ),
            builder: (context, child) {
              final scale = 1 + pulseAmount * _animationController.value;

              return SizedBox(
                width: 156,
                height: 156,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: scale,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        padding: EdgeInsets.all(isActive ? 12 : 6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: config.color.withValues(
                            alpha: isActive ? 0.18 : 0.06,
                          ),
                          border: Border.all(
                            color: config.color.withValues(
                              alpha: isActive ? 0.7 : 0.25,
                            ),
                            width: isActive ? 3 : 1.5,
                          ),
                        ),
                        child: child,
                      ),
                    ),
                    if (isProcessing)
                      RotationTransition(
                        key: const ValueKey('avatar-processing-ring'),
                        turns: _animationController,
                        child: SizedBox(
                          width: 150,
                          height: 150,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: 0.22,
                            color: config.color.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(
          statusLabel,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
