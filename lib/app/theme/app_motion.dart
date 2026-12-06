import 'package:material_ui/material_ui.dart';

/// Motion durations from PRD-Design-Duodle.md section 8.
abstract final class AppMotion {
  static const Duration buttonPress = Duration(milliseconds: 100);
  static const Duration moodSelect = Duration(milliseconds: 150);
  static const Duration stateSwitch = Duration(milliseconds: 180);
  static const Duration openLetter = Duration(milliseconds: 220);

  /// Respect reduced-motion preference; callers degrade transitions when set.
  static Duration adapt(BuildContext context, Duration base) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
}
