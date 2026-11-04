import 'package:flutter/material.dart';

class AppColors {
  // 60% Neutral Canvas
  static const Color background = Color(0xFFF8FAFC);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color cardOuterBezel = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFEDF2F7);

  // 30% Typography & Dark Elements
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF334155);
  static const Color textMuted = Color(0xFF64748B);
  static const Color iconColor = Color(0xFF475569);

  // 10% High-Intent Accents
  static const Color primary = Color(0xFF0284C7); // Sky 600
  static const Color primaryDark = Color(0xFF0369A1);
  static const Color accentSuccess = Color(0xFF059669); // Emerald 600
  static const Color accentWarning = Color(0xFFD97706); // Amber 600
  static const Color accentDanger = Color(0xFFDC2626); // Crimson 600
  static const Color scheduleH = Color(0xFFDC2626);
  static const Color scheduleH1 = Color(0xFFD97706);
  static const Color scheduleOTC = Color(0xFF0284C7);

  // Ambient Shadows
  static const List<BoxShadow> ambientShadow = [
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 16,
      offset: Offset(0, 6),
      spreadRadius: 0,
    ),
  ];

  static const List<BoxShadow> buttonShadow = [
    BoxShadow(
      color: Color(0x20059669),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];
}

class AppTypography {
  static const TextStyle display = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    letterSpacing: -0.6,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.4,
  );

  static const TextStyle subtitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    letterSpacing: -0.2,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  // Monospace tabular figures for financial prices and stock counts
  static const TextStyle tabularPrice = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: -0.2,
  );

  static const TextStyle tabularLarge = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w900,
    color: AppColors.accentSuccess,
    fontFeatures: [FontFeature.tabularFigures()],
    letterSpacing: -0.5,
  );
}
