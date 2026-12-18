import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand (matches Aju POS reference)
  static const Color primary = Color(0xFF9B2F00);
  static const Color primaryDark = Color(0xFF722202);
  static const Color primaryContainer = Color(0xFFC2410C);
  static const Color primarySoft = Color(0xFFFFDBD0);
  static const Color onPrimaryContainer = Color(0xFFFFECE7);

  // Neutrals & Surfaces
  static const Color background = Color(0xFFFBF9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF5F3F0);
  static const Color surfaceSubtle = Color(0xFFEFEEEB);
  static const Color border = Color(0xFFE4E2DF);

  // Text & Icons
  static const Color textPrimary = Color(0xFF1B1C1A);
  static const Color textSecondary = Color(0xFF59413A);
  static const Color navInactive = Color(0xFF59413A);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryMuted = Colors.white70;
  static const Color onPrimaryTrack = Colors.white24;

  // Semantic — Sales / Net / Success (Secondary)
  static const Color salesBg = Color(0xFF86F2E4);
  static const Color salesInk = Color(0xFF006A61);
  static const Color salesBadgeInk = Color(0xFF006F66);
  static const Color success = Color(0xFF006A61);
  static const Color positive = Color(0xFF006A61);

  // Semantic — Expenses / Error / Alerts
  static const Color expenseBg = Color(0xFFFFDAD6);
  static const Color expenseInk = Color(0xFF93000A);
  static const Color warning = Color(0xFFC2410C);
  static const Color error = Color(0xFFBA1A1A);
  static const Color licenseLowStart = Color(0xFF93000A);
  static const Color licenseLowEnd = Color(0xFFBA1A1A);

  // Semantic — Purchases / Bills / Products / Info (Tertiary)
  static const Color info = Color(0xFF0051AF);
  static const Color infoBg = Color(0xFFD8E2FF);
  static const Color infoInk = Color(0xFF004494);
}
