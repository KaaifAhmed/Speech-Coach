import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'companion_state.dart';

/// Minimal, audio-responsive pill-bar waveform for TalkingBud.
class VoiceWaveform extends StatefulWidget {
  const VoiceWaveform({
    super.key,
    required this.state,
    this.audioLevel = 0.0,
    this.height = 40,
    this.barCount = 25,
    this.reduceMotion,
  });

  final ConversationState state;
  final double audioLevel;
  final double height;
  final int barCount;
  final bool? reduceMotion;

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _smoothedAudio = 0.0;
  double _smoothedEnergy = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _smoothedEnergy = _targetEnergy(widget.state);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLoop();
  }

  @override
  void didUpdateWidget(covariant VoiceWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _syncLoop();
    }
  }

  bool get _isReducedMotion =>
      widget.reduceMotion ?? MediaQuery.disableAnimationsOf(context);

  bool get _isAnimatingState =>
      widget.state == ConversationState.speaking ||
      widget.state == ConversationState.listening;

  double _targetEnergy(ConversationState state) {
    return switch (state) {
      ConversationState.speaking => 1.0,
      ConversationState.listening => 0.25,
      ConversationState.idle ||
      ConversationState.thinking ||
      ConversationState.paused ||
      ConversationState.disconnected =>
        0.15,
    };
  }

  void _syncLoop() {
    if (!mounted) return;
    if (_isReducedMotion) {
      _controller.stop();
      setState(() {
        _smoothedAudio = 0.0;
        _smoothedEnergy = 0.0;
      });
    } else if (!_controller.isAnimating &&
        (_isAnimatingState || _smoothedEnergy > 0.01 || _smoothedAudio > 0.01)) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final targetAudio = widget.audioLevel.clamp(0.0, 1.0);
            _smoothedAudio += (targetAudio - _smoothedAudio) * 0.10;
            _smoothedEnergy +=
                (_targetEnergy(widget.state) - _smoothedEnergy) * 0.08;

            if (!_isAnimatingState &&
                _smoothedEnergy < 0.01 &&
                _smoothedAudio < 0.01 &&
                _controller.isAnimating) {
              _smoothedEnergy = 0.0;
              _smoothedAudio = 0.0;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_isAnimatingState) _controller.stop();
              });
            }

            return CustomPaint(
              size: Size(widget.barCount * 5.0, widget.height),
              painter: _VoiceWaveformPainter(
                barCount: widget.barCount,
                pulse: _isReducedMotion
                    ? 0.0
                    : 0.5 - 0.5 * math.cos(_controller.value * 2 * math.pi),
                energy: _isReducedMotion ? 0.0 : _smoothedEnergy,
                audioLevel: _isReducedMotion ? 0.0 : _smoothedAudio,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VoiceWaveformPainter extends CustomPainter {
  _VoiceWaveformPainter({
    required this.barCount,
    required this.pulse,
    required this.energy,
    required this.audioLevel,
  })  : _primaryPaint = Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.fill,
        _secondaryPaint = Paint()
          ..color = AppColors.secondary
          ..style = PaintingStyle.fill;

  final int barCount;
  final double pulse;
  final double energy;
  final double audioLevel;

  final Paint _primaryPaint;
  final Paint _secondaryPaint;

  @override
  void paint(Canvas canvas, Size size) {
    const barWidth = 5.0;
    const spacing = 5.0;
    final totalWidth = barCount * barWidth + (barCount - 1) * spacing;
    final startX = (size.width - totalWidth) / 2;
    final centerY = size.height / 2;
    final maxBarHeight = size.height - 4;
    const minBarHeight = 3.0;

    // Entire wave moves together; falls back to gentle pulse when audioLevel is 0.
    final drive = energy *
        (audioLevel > 0.02
            ? (0.25 + 0.75 * audioLevel)
            : (0.25 + 0.55 * pulse));

    for (var i = 0; i < barCount; i++) {
      final norm = (i / (barCount - 1)) * 2 - 1; // -1.0 .. 1.0
      // Center-weighted bell curve tapering down to the sides.
      final envelope = math.exp(-norm * norm * 2.6);
      // Subtle fixed per-bar texture (no left-to-right traveling wave).
      final texture = 0.72 + 0.28 * math.cos(i * 1.9).abs();
      final barHeight =
          minBarHeight + (maxBarHeight - minBarHeight) * drive * envelope * texture;

      final left = startX + i * (barWidth + spacing);
      final top = centerY - barHeight / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        const Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(
        rect,
        i.isEven ? _primaryPaint : _primaryPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceWaveformPainter oldDelegate) {
    return oldDelegate.pulse != pulse ||
        oldDelegate.energy != energy ||
        oldDelegate.audioLevel != audioLevel ||
        oldDelegate.barCount != barCount;
  }
}
