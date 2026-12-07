import 'package:material_ui/material_ui.dart';

/// Motion durations from PRD-Design-Duodle.md section 8.
abstract final class AppMotion {
  static const Duration buttonPress = Duration(milliseconds: 100);

  /// Respect reduced-motion preference; callers degrade transitions when set.
  static Duration adapt(BuildContext context, Duration base) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
}
