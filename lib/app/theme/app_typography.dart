import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Type scale from PRD-Design-Duodle.md section 4.2.
/// Handwritten font only for short titles/accents — never body, input,
/// error, pairing codes or security information.
abstract final class AppTypography {
  static const String display = 'PatrickHand';
  static const String body = 'Nunito';

  /// Anniversary, emotional headlines — 36/44
  static TextStyle display1(BuildContext context) => TextStyle(
        fontFamily: display,
        fontSize: 36,
        height: 44 / 36,
        color: AppColors.ink,
      );

  /// Page titles — 30/38
  static TextStyle h1(BuildContext context) => TextStyle(
        fontFamily: display,
        fontSize: 30,
        height: 38 / 30,
        color: AppColors.ink,
      );

  /// Section headings — 22/28
  static TextStyle h2(BuildContext context) => TextStyle(
        fontFamily: body,
        fontWeight: FontWeight.w700,
        fontSize: 22,
        height: 28 / 22,
        color: AppColors.ink,
      );

  /// Item and card titles — 18/24
  static TextStyle title(BuildContext context) => TextStyle(
        fontFamily: body,
        fontWeight: FontWeight.w600,
        fontSize: 18,
        height: 24 / 18,
        color: AppColors.ink,
      );

  /// Letter bodies and descriptions — 16/24
  static TextStyle bodyText(BuildContext context) => TextStyle(
        fontFamily: body,
        fontSize: 16,
        height: 24 / 16,
        color: AppColors.ink,
      );

  /// CTA and forms — 16/22
  static TextStyle buttonText(BuildContext context) => TextStyle(
        fontFamily: body,
        fontWeight: FontWeight.w700,
        fontSize: 16,
        height: 22 / 16,
      );

  /// Dates and metadata — 12-13/18
  static TextStyle caption(BuildContext context) => TextStyle(
        fontFamily: body,
        fontWeight: FontWeight.w600,
        fontSize: 12.5,
        height: 18 / 12.5,
        color: AppColors.inkMuted,
      );
}
