import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'companion_personality.dart';

/// CustomPainter that draws two overlapping organic speech-bubble forms
/// in Forest Teal (#245D56) and Soft Sage (#A8C9B8) on a transparent canvas.
class CompanionOrbPainter extends CustomPainter {
  CompanionOrbPainter({
    required this.breathProgress,
    required this.deformProgress,
    required this.scale,
    required this.driftFactor,
    this.personality = CompanionPersonality.alex,
    this.primaryColor = AppColors.primary,
    this.secondaryColor = AppColors.secondary,
  })  : _primaryPaint = Paint()
          ..color = primaryColor.withValues(alpha: 0.94)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
        _secondaryPaint = Paint()
          ..color = secondaryColor.withValues(alpha: 0.86)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;

  final double breathProgress;
  final double deformProgress;
  final double scale;
  final double driftFactor;
  final CompanionPersonality personality;
  final Color primaryColor;
  final Color secondaryColor;

  final Paint _primaryPaint;
  final Paint _secondaryPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final baseR = math.min(size.width, size.height) * 0.30 * scale;

    final angle = deformProgress * 2 * math.pi;
    final breathWave = math.sin(breathProgress * 2 * math.pi);

    // Subtle asymmetrical drift between the two overlapping forms.
    final spread = personality.spreadFactor;
    final primaryCenter = Offset(
      cx - baseR * spread + math.cos(angle) * baseR * 0.05 * driftFactor,
      cy - baseR * 0.06 + math.sin(angle) * baseR * 0.04 * driftFactor,
    );
    final secondaryCenter = Offset(
      cx + baseR * (spread + 0.02) - math.cos(angle) * baseR * 0.06 * driftFactor,
      cy + baseR * 0.10 - math.sin(angle) * baseR * 0.05 * driftFactor,
    );

    final wobble = (0.055 * driftFactor + 0.02) * personality.wobbleFactor;
    final primaryPath = _buildOrganicBlob(
      center: primaryCenter,
      radius: baseR *
          personality.primaryRadiusFactor *
          (1.0 + 0.02 * breathWave),
      phase: angle,
      wobble: wobble,
    );
    final secondaryPath = _buildOrganicBlob(
      center: secondaryCenter,
      radius: baseR *
          personality.secondaryRadiusFactor *
          (1.0 - 0.015 * breathWave),
      phase: angle + 1.4,
      wobble: wobble * 1.15,
    );

    if (personality.primaryOnTop) {
      canvas.drawPath(secondaryPath, _secondaryPaint);
      canvas.drawPath(primaryPath, _primaryPaint);
    } else {
      canvas.drawPath(primaryPath, _primaryPaint);
      canvas.drawPath(secondaryPath, _secondaryPaint);
    }
  }

  Path _buildOrganicBlob({
    required Offset center,
    required double radius,
    required double phase,
    required double wobble,
  }) {
    const count = 6;
    final points = <Offset>[];
    for (var i = 0; i < count; i++) {
      final theta = (i / count) * 2 * math.pi;
      final r = radius *
          (1.0 + wobble * math.sin(theta * 2 + phase) +
              (wobble * 0.5) * math.cos(theta * 3 - phase));
      points.add(Offset(
        center.dx + r * math.cos(theta),
        center.dy + r * math.sin(theta),
      ));
    }

    final path = Path();
    for (var i = 0; i < count; i++) {
      final p0 = points[i];
      final p1 = points[(i + 1) % count];
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      if (i == 0) {
        final prev = points[count - 1];
        path.moveTo((prev.dx + p0.dx) / 2, (prev.dy + p0.dy) / 2);
      }
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant CompanionOrbPainter oldDelegate) {
    return oldDelegate.breathProgress != breathProgress ||
        oldDelegate.deformProgress != deformProgress ||
        oldDelegate.scale != scale ||
        oldDelegate.driftFactor != driftFactor ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
