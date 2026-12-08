import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Type scale from PRD-Design-Duodle (1).md section 4.2 / `01 Foundations`.
/// Handwritten font only for short titles/accents — never body, input,
/// error, pairing codes or security information.
abstract final class AppTypography {
  static const String display = 'GochiHand';
  static const String body = 'Gaegu';

  /// Pairing codes, errors and security text use the system monospace
  /// fallback (§4.2), never the handwritten face.
  static const String mono = 'monospace';

  /// Display · Gochi Hand 36/44 — anniversary, counter, headline.
  static TextStyle display1(BuildContext context) => TextStyle(
    fontFamily: display,
    fontSize: 36,
    height: 44 / 36,
    color: AppColors.ink,
  );

  /// Heading 1 · Gochi Hand 30/40 — page title.
  static TextStyle h1(BuildContext context) => TextStyle(
    fontFamily: display,
    fontSize: 30,
    height: 40 / 30,
    color: AppColors.ink,
  );

  /// Heading 2 · Gaegu Bold 22/30 — section title.
  static TextStyle h2(BuildContext context) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    height: 30 / 22,
    color: AppColors.ink,
  );

  /// Title · Gaegu Bold 18/26 — item and card titles.
  static TextStyle title(BuildContext context) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 18,
    height: 26 / 18,
    color: AppColors.ink,
  );

  /// Body · Gaegu Regular 16/26 — letters, descriptions, forms.
  static TextStyle bodyText(BuildContext context) => TextStyle(
    fontFamily: body,
    fontSize: 16,
    height: 26 / 16,
    color: AppColors.ink,
  );

  /// Button · Gaegu Bold 16/24.
  static TextStyle button(BuildContext context) => const TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    height: 24 / 16,
  );

  /// Navigation · Gaegu Bold 14/20 — bottom bar labels.
  static TextStyle navigation(BuildContext context) => const TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 14,
    height: 20 / 14,
  );

  /// Caption · Gaegu Bold 13/20 — dates and metadata.
  static TextStyle caption(BuildContext context) => TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    height: 20 / 13,
    color: AppColors.inkMuted,
  );

  /// Code / sensitive text · system monospace 16/24.
  static TextStyle code(BuildContext context) => const TextStyle(
    fontFamily: mono,
    fontSize: 16,
    height: 24 / 16,
    color: AppColors.ink,
  );
}
