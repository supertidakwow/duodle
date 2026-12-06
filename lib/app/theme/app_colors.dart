import 'package:material_ui/material_ui.dart';

/// Design tokens from PRD-Design-Duodle.md section 4.1.
/// Warm light theme only; dark mode is backlog (not a simple inversion).
abstract final class AppColors {
  // Surfaces
  static const Color background = Color(0xFFFFF8EE); // Warm Paper
  static const Color surface = Color(0xFFFFFCF6); // Porcelain Paper
  static const Color surfaceSecondary = Color(0xFFF4E6D3); // Vanilla

  // Primary & accents
  static const Color primary = Color(0xFFA34E37); // Terracotta
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color peach = Color(0xFFEAB49B); // Dusty Peach
  static const Color honey = Color(0xFFEBC47D);
  static const Color olive = Color(0xFFB5B89A); // Soft Olive
  static const Color rose = Color(0xFFD9A49D); // Rose Clay

  // Ink
  static const Color ink = Color(0xFF382D28); // Coffee Ink
  static const Color inkMuted = Color(0xFF6F5B50); // Muted Ink

  // Lines
  static const Color outline = Color(0xFF8B7564);
  static const Color outlineDecorative = Color(0xFFDBC8B4);

  // Status
  static const Color success = Color(0xFF426448);
  static const Color error = Color(0xFFA02F32);
  static const Color warning = Color(0xFF78531F);
}
