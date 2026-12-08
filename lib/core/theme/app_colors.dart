import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Primary Palette — Luminous Cyber-Vault Accents
  static const Color primary = Color(0xFF00E5FF); // Electric Cyan
  static const Color primaryDark = Color(0xFF00B8D4);
  static const Color secondary = Color(0xFF7C6BFF); // Luminous Iris
  static const Color accent = Color(0xFF00F5A0); // Neon Mint

  // Surface Elevation Tiers — Obsidian Midnight Palette
  static const Color background = Color(0xFF070B14); // Deep Obsidian
  static const Color surface = Color(0xFF0D1424); // Elevated Surface
  static const Color surfaceCard = Color(0xFF131C31); // Card Surface
  static const Color surfaceElevated = Color(0xFF19253F); // Modal / Highlight Card
  static const Color inputField = Color(0xFF162038); // Input Container

  // Borders & Dividers
  static const Color border = Color(0xFF233252);
  static const Color borderBright = Color(0xFF334975);
  static const Color borderFocused = Color(0xFF00E5FF);

  // Text Colors
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Status & Feedback
  static const Color error = Color(0xFFFF5C6C);
  static const Color success = Color(0xFF00E68A);
  static const Color warning = Color(0xFFFFB020);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF00E5FF), Color(0xFF7C6BFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient mintGradient = LinearGradient(
    colors: [Color(0xFF00F5A0), Color(0xFF00B8D4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [Color(0xFF070B14), Color(0xFF0B1222), Color(0xFF080D19)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF16213B), Color(0xFF10182C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroBannerGradient = LinearGradient(
    colors: [Color(0xFF102542), Color(0xFF0D1A32)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
