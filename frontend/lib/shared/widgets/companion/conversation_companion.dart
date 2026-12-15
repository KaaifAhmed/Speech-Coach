import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'companion_orb_painter.dart';
import 'companion_personality.dart';
import 'companion_state.dart';

/// Reusable animated conversation companion orb for TalkingBud.
class ConversationCompanion extends StatefulWidget {
  const ConversationCompanion({
    super.key,
    required this.state,
    this.audioLevel = 0.0,
    this.size = 120,
    this.reduceMotion,
    this.personality = CompanionPersonality.alex,
    this.primaryColor = AppColors.primary,
    this.secondaryColor = AppColors.secondary,
  });

  final ConversationState state;
  final double audioLevel;
  final double size;
  final bool? reduceMotion;
  final CompanionPersonality personality;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  State<ConversationCompanion> createState() => _ConversationCompanionState();
}

class _ConversationCompanionState extends State<ConversationCompanion>
    with TickerProviderStateMixin {
  late final AnimationController _loopController;
  late final AnimationController _transitionController;

  double _fromScale = 1.0;
  double _toScale = 1.035;
  double _fromDrift = 0.25;
  double _toDrift = 0.25;

  @override
  void initState() {
    super.initState();
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1.0,
    );
    _applyStateTargets(widget.state, animate: false, syncLoop: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant ConversationCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _applyStateTargets(widget.state, animate: true);
    }
    if (oldWidget.reduceMotion != widget.reduceMotion) {
      _syncLoop();
    }
  }

  bool get _isReducedMotion =>
      widget.reduceMotion ?? MediaQuery.disableAnimationsOf(context);

  bool get _isInactive =>
      widget.state == ConversationState.paused ||
      widget.state == ConversationState.disconnected;

  Duration _transitionDurationFor(ConversationState next) {
    return switch (next) {
      ConversationState.listening => const Duration(milliseconds: 250),
      ConversationState.thinking => const Duration(milliseconds: 300),
      ConversationState.speaking => const Duration(milliseconds: 250),
      ConversationState.idle => const Duration(milliseconds: 400),
      ConversationState.paused ||
      ConversationState.disconnected =>
        const Duration(milliseconds: 300),
    };
  }

  (double scale, double drift) _targetsFor(ConversationState state) {
    return switch (state) {
      ConversationState.idle => (1.02, 0.25),
      ConversationState.listening => (1.045, 0.55),
      ConversationState.thinking => (1.025, 0.80),
      ConversationState.speaking => (1.06, 1.0),
      ConversationState.paused ||
      ConversationState.disconnected =>
        (1.0, 0.05),
    };
  }

  void _applyStateTargets(
    ConversationState next, {
    required bool animate,
    bool syncLoop = true,
  }) {
    final t = _transitionController.value;
    _fromScale = _fromScale + (_toScale - _fromScale) * t;
    _fromDrift = _fromDrift + (_toDrift - _fromDrift) * t;
    final (nextScale, nextDrift) = _targetsFor(next);
    _toScale = nextScale;
    _toDrift = nextDrift;

    _transitionController.duration = _transitionDurationFor(next);
    if (animate && !_isReducedMotion) {
      _transitionController.forward(from: 0.0);
    } else {
      _transitionController.value = 1.0;
    }
    if (syncLoop) {
      _syncLoop();
    }
  }

  void _syncLoop() {
    if (!mounted) return;
    if (_isReducedMotion || _isInactive) {
      _loopController.stop();
    } else if (!_loopController.isAnimating) {
      _loopController.repeat();
    }
  }

  @override
  void dispose() {
    _loopController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_loopController, _transitionController]),
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_transitionController.value);
            final baseScale = _fromScale + (_toScale - _fromScale) * t;
            final drift = _fromDrift + (_toDrift - _fromDrift) * t;

            final clampedAudio = widget.audioLevel.clamp(0.0, 1.0);
            final audioBoost = switch (widget.state) {
              ConversationState.listening => clampedAudio * 0.025,
              ConversationState.speaking => clampedAudio * 0.035,
              _ => 0.0,
            };

            final breath = _isReducedMotion || _isInactive
                ? 0.0
                : 0.5 - 0.5 * math.cos(_loopController.value * 2 * math.pi);

            return CustomPaint(
              size: Size.square(widget.size),
              painter: CompanionOrbPainter(
                breathProgress: breath,
                deformProgress: _isReducedMotion || _isInactive
                    ? 0.0
                    : _loopController.value,
                scale: baseScale + audioBoost,
                driftFactor: drift,
                personality: widget.personality,
                primaryColor: widget.primaryColor,
                secondaryColor: widget.secondaryColor,
              ),
            );
          },
        ),
      ),
    );
  }
}
