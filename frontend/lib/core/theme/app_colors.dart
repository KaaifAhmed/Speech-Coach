import 'package:flutter/material.dart';

/// Centralized color tokens for TalkingBud (docs/flutter-design.md).
class AppColors {
  AppColors._();

  // Official brand palette
  static const Color primary = Color(0xFF245D56); // Forest Teal
  static const Color secondary = Color(0xFFA8C9B8); // Soft Sage
  static const Color background = Color(0xFFF5F0E8); // Warm Ivory
  static const Color terracotta = Color(0xFFD99578); // Terracotta
  static const Color charcoal = Color(0xFF303B38); // Charcoal
  static const Color sand = Color(0xFFE8E1D6); // Sand

  // Surface tokens
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = sand;
  static const Color surfaceSubtle = Color(0xFFF0ECE4);
  static const Color surfaceBrand = Color(0xFFE7F0EB);
  static const Color surfaceDark = primary;

  // Text tokens
  static const Color textPrimary = charcoal;
  static const Color textSecondary = Color(0xFF65716C);
  static const Color textTertiary = Color(0xFF89928D);
  static const Color textInverse = Color(0xFFFFFFFF);
  static const Color textBrand = primary;
  static const Color textDisabled = Color(0xFFA3AAA5);

  // Semantic colors
  static const Color success = Color(0xFF347A59);
  static const Color successBackground = Color(0xFFE7F1E9);
  static const Color warning = Color(0xFFB87936);
  static const Color warningBackground = Color(0xFFF7EEDF);
  static const Color error = Color(0xFFB94B46);
  static const Color errorBackground = Color(0xFFF8E9E6);
  static const Color info = Color(0xFF4D91A9);
  static const Color infoBackground = Color(0xFFE8F1F4);
}
