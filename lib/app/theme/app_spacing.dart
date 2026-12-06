/// Spacing and shape tokens from PRD-Design-Duodle.md section 4.3.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Page margin; may reduce to [l] on narrow screens.
  static const double pageMargin = 20;

  // Corner radius: 8 chip, 12 input, 16 card.
  static const double chipRadius = 8;
  static const double inputRadius = 12;
  static const double cardRadius = 16;

  /// Minimum touch target per NFR-07 / section 4.3.
  static const double minTouchTarget = 48;
}
