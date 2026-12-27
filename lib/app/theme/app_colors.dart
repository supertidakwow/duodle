import 'package:material_ui/material_ui.dart';

/// Immutable color token set for the Warm Doodle Scrapbook design system.
/// Light and dark palettes are defined in full (never naive color inversion).
final class DuodlePalette {
  const DuodlePalette({
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.primary,
    required this.onPrimary,
    required this.peach,
    required this.honey,
    required this.olive,
    required this.sage,
    required this.blush,
    required this.rose,
    required this.ink,
    required this.inkMuted,
    required this.outline,
    required this.outlineDecorative,
    required this.success,
    required this.error,
    required this.warning,
    required this.creamCard,
    required this.oliveCard,
    required this.butterCard,
    required this.postcardInner1,
    required this.postcardInner2,
    required this.leafDark,
    required this.honeyDark,
    required this.sageDark,
    required this.forestDark,
    required this.scrim,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.avatarBg,
  });

  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color primary;
  final Color onPrimary;
  final Color peach;
  final Color honey;
  final Color olive;
  final Color sage;
  final Color blush;
  final Color rose;
  final Color ink;
  final Color inkMuted;
  final Color outline;
  final Color outlineDecorative;
  final Color success;
  final Color error;
  final Color warning;
  final Color creamCard;
  final Color oliveCard;
  final Color butterCard;
  final Color postcardInner1;
  final Color postcardInner2;
  final Color leafDark;
  final Color honeyDark;
  final Color sageDark;
  final Color forestDark;
  final Color scrim;
  final Color inverseSurface;
  final Color onInverseSurface;
  final Color avatarBg;

  static const light = DuodlePalette(
    background: Color(0xFFFFF8EE), // Warm Paper
    surface: Color(0xFFFFFCF6), // Porcelain Paper
    surfaceSecondary: Color(0xFFF4E6D3), // Vanilla
    primary: Color(0xFFA34E37), // Terracotta
    onPrimary: Color(0xFFFFFFFF),
    peach: Color(0xFFEAB49B), // Dusty Peach
    honey: Color(0xFFEBC47D),
    olive: Color(0xFFB5B89A), // Soft Olive
    sage: Color(0xFFCBD3B1),
    blush: Color(0xFFEDC3AC),
    rose: Color(0xFFD9A49D), // Rose Clay
    ink: Color(0xFF382D28), // Coffee Ink
    inkMuted: Color(0xFF6F5B50), // Muted Ink
    outline: Color(0xFF8B7564),
    outlineDecorative: Color(0xFFDBC8B4),
    success: Color(0xFF426448),
    error: Color(0xFFA02F32),
    warning: Color(0xFF78531F),
    creamCard: Color(0xFFF1E5CE),
    oliveCard: Color(0xFFE2E5D2),
    butterCard: Color(0xFFF3DFB7),
    postcardInner1: Color(0xFFE9DDBB),
    postcardInner2: Color(0xFFECD2AC),
    leafDark: Color(0xFF647354),
    honeyDark: Color(0xFFAD741E),
    sageDark: Color(0xFF829174),
    forestDark: Color(0xFF596F5A),
    scrim: Color(0xFF1A1411),
    inverseSurface: Color(0xFF382D28),
    onInverseSurface: Color(0xFFFFFCF6),
    avatarBg: Color(0xFF382D28),
  );

  static const dark = DuodlePalette(
    background: Color(0xFF1B1613), // Warm Charcoal/Espresso
    surface: Color(0xFF261F1B),
    surfaceSecondary: Color(0xFF322923),
    primary: Color(0xFFC46448), // Warm Terracotta
    onPrimary: Color(0xFFFFFDF9),
    peach: Color(0xFFC98F75),
    honey: Color(0xFFD9AE62),
    olive: Color(0xFF8F997A),
    sage: Color(0xFF6E7D61),
    blush: Color(0xFF6E4B42),
    rose: Color(0xFFB87E78),
    ink: Color(0xFFF2E7DB),
    inkMuted: Color(0xFFB5A394),
    outline: Color(0xFF8C7766),
    outlineDecorative: Color(0xFF453930),
    success: Color(0xFF7EB084),
    error: Color(0xFFE06C6E),
    warning: Color(0xFFE0B36B),
    creamCard: Color(0xFF2E251E),
    oliveCard: Color(0xFF252A22),
    butterCard: Color(0xFF332A1E),
    postcardInner1: Color(0xFF2D261E),
    postcardInner2: Color(0xFF382D22),
    leafDark: Color(0xFF8DA67B),
    honeyDark: Color(0xFFD9A54A),
    sageDark: Color(0xFF6E7E62),
    forestDark: Color(0xFF4E6350),
    scrim: Color(0xFF1A1411),
    inverseSurface: Color(0xFFEDE0D4),
    onInverseSurface: Color(0xFF1B1613),
    avatarBg: Color(0xFF3A2F29),
  );
}

/// Design tokens from PRD-Design-Duodle.md section 4.1.
/// Single source of truth for the active light/dark scrapbook palette.
abstract final class AppColors {
  static DuodlePalette _current = DuodlePalette.light;

  static DuodlePalette get current => _current;
  static bool get isDark => identical(_current, DuodlePalette.dark);

  static void apply(Brightness brightness) {
    _current =
        brightness == Brightness.dark ? DuodlePalette.dark : DuodlePalette.light;
  }

  // Surfaces
  static Color get background => _current.background;
  static Color get surface => _current.surface;
  static Color get surfaceSecondary => _current.surfaceSecondary;

  // Primary & accents
  static Color get primary => _current.primary;
  static Color get onPrimary => _current.onPrimary;
  static Color get peach => _current.peach;
  static Color get honey => _current.honey;
  static Color get olive => _current.olive;
  static Color get rose => _current.rose;

  // Ink
  static Color get ink => _current.ink;
  static Color get inkMuted => _current.inkMuted;

  // Lines
  static Color get outline => _current.outline;
  static Color get outlineDecorative => _current.outlineDecorative;

  // Status
  static Color get success => _current.success;
  static Color get error => _current.error;
  static Color get warning => _current.warning;

  // Contrast-safe utility surfaces
  static Color get scrim => _current.scrim;
  static Color get inverseSurface => _current.inverseSurface;
  static Color get onInverseSurface => _current.onInverseSurface;
  static Color get avatarBg => _current.avatarBg;
}
