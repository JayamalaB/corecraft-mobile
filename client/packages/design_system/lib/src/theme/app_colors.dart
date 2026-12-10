import 'package:flutter/material.dart';

abstract final class AppColors {
  // Brand
  static const Color primary = Color(0xFF0E2A6D); // Navy
  static const Color secondary = Color(0xFF0A5BC4); // Royal Blue
  static const Color accent = Color(0xFFF7941D); // Orange

  // Tints & surfaces
  static const Color primaryTint = Color(0xFFE3F0FD);
  static const Color background = Color(0xFFF2F8FE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD6E4F5);

  // Text
  static const Color textPrimary = Color(0xFF13213F);
  static const Color textSecondary = Color(0xFF5B6678);
  static const Color textHint = Color(0xFF9AA4B2);

  // Status — success
  static const Color success = Color(0xFF16A34A);
  static const Color successTint = Color(0xFFE7F6EC);

  // Status — warning
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningTint = Color(0xFFFEF3E2);

  // Status — error
  static const Color error = Color(0xFFDC2626);
  static const Color errorTint = Color(0xFFFDECEC);

  // Status — info (reuses secondary blue)
  static const Color info = Color(0xFF0A5BC4);
  static const Color infoTint = Color(0xFFE3F0FD);
}
