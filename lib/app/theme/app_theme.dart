import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

export 'app_spacing.dart' show AppSpacing;

/// Material 3 foundation customized with the Warm Doodle Scrapbook tokens.
/// Widgets consume tokens via the theme or active palette, never hardcoded hex.
ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final p =
      brightness == Brightness.dark ? DuodlePalette.dark : DuodlePalette.light;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.olive,
    onSecondary: p.ink,
    surface: p.surface,
    onSurface: p.ink,
    surfaceContainerHighest: p.surfaceSecondary,
    onSurfaceVariant: p.inkMuted,
    error: p.error,
    onError: p.onPrimary,
    outline: p.outline,
    outlineVariant: p.outlineDecorative,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    fontFamily: 'Gaegu',
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      displayColor: p.ink,
      bodyColor: p.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: 'GochiHand',
        fontSize: 26,
        fontWeight: FontWeight.w400,
        color: p.ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      // Tab items must not carry a background: no pill indicator, transparent
      indicatorColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.primary : p.inkMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Gaegu',
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: states.contains(WidgetState.selected) ? p.primary : p.inkMuted,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        minimumSize: const Size(0, AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: const TextStyle(
          fontFamily: 'Gaegu',
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primary,
        side: BorderSide(color: p.primary, width: 1.5),
        minimumSize: const Size(0, AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: const TextStyle(
          fontFamily: 'Gaegu',
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primary,
        minimumSize: const Size(0, AppSpacing.minTouchTarget),
        textStyle: const TextStyle(
          fontFamily: 'Gaegu',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: TextStyle(color: p.inkMuted),
      labelStyle: TextStyle(color: p.ink),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.l,
        vertical: AppSpacing.m,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.outlineDecorative),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.outlineDecorative),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.error, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: BorderSide(color: p.outlineDecorative),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: p.outlineDecorative,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.inverseSurface,
      contentTextStyle: TextStyle(
        fontFamily: 'Gaegu',
        fontSize: 15,
        color: p.onInverseSurface,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.cardRadius),
        ),
      ),
      showDragHandle: true,
    ),
  );
}

/// Spacing and shape tokens live in `app_spacing.dart` (single source),
/// re-exported here so existing imports keep working.

/// Single reusable theme class for every dart file (PRD-Design section 4
/// tokens). Color and text-style getters delegate to [AppColors.current].
abstract final class DuodleTheme {
  // Fonts
  static const String fontDisplay = 'GochiHand';

  /// Pairing codes, errors and security text use the system monospace
  /// fallback (PRD-Design §4.2) — never the handwritten display face.
  static const String fontMono = 'monospace';
  static const String fontBody = 'Gaegu';

  // Colors (active palette)
  static Color get paper => AppColors.current.background;
  static Color get sheet => AppColors.current.surface;
  static Color get vanilla => AppColors.current.surfaceSecondary;
  static Color get background => AppColors.current.background;
  static Color get surface => AppColors.current.surface;
  static Color get surfaceSecondary => AppColors.current.surfaceSecondary;
  static Color get clay => AppColors.current.primary;
  static Color get primary => AppColors.current.primary;
  static Color get onPrimary => AppColors.current.onPrimary;
  static Color get peach => AppColors.current.peach;
  static Color get honey => AppColors.current.honey;
  static Color get olive => AppColors.current.olive;
  static Color get sage => AppColors.current.sage;
  static Color get blush => AppColors.current.blush;
  static Color get rose => AppColors.current.rose;
  static Color get ink => AppColors.current.ink;
  static Color get muted => AppColors.current.inkMuted;
  static Color get inkMuted => AppColors.current.inkMuted;
  static Color get line => AppColors.current.outlineDecorative;
  static Color get outlineDecorative => AppColors.current.outlineDecorative;
  static Color get outline => AppColors.current.outline;
  static Color get success => AppColors.current.success;
  static Color get error => AppColors.current.error;
  static Color get warning => AppColors.current.warning;

  // Illustration/demo palette
  static Color get creamCard => AppColors.current.creamCard;
  static Color get oliveCard => AppColors.current.oliveCard;
  static Color get butterCard => AppColors.current.butterCard;
  static Color get postcardInner1 => AppColors.current.postcardInner1;
  static Color get postcardInner2 => AppColors.current.postcardInner2;
  static Color get leafDark => AppColors.current.leafDark;
  static Color get honeyDark => AppColors.current.honeyDark;
  static Color get sageDark => AppColors.current.sageDark;
  static Color get forestDark => AppColors.current.forestDark;

  // Contrast-safe utility surfaces
  static Color get scrim => AppColors.current.scrim;
  static Color get inverseSurface => AppColors.current.inverseSurface;
  static Color get onInverseSurface => AppColors.current.onInverseSurface;
  static Color get avatarBg => AppColors.current.avatarBg;

  // Spacing
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double pageMargin = 20;
  static const double chipRadius = 8;
  static const double inputRadius = 12;
  static const double cardRadius = 16;
  static const double minTouchTarget = 48;
  static const SizedBox gap = SizedBox(height: l);
  static const SizedBox smallGap = SizedBox(height: s);

  // Text styles — scale from PRD-Design §4.2 / `01 Foundations`.
  static TextStyle get script => TextStyle(
    fontFamily: fontDisplay,
    color: ink,
    height: 1.05,
  );

  /// Display · Gochi Hand 36/44 — anniversary, counter, headline.
  static TextStyle get display1 => TextStyle(
    fontFamily: fontDisplay,
    fontSize: 36,
    height: 44 / 36,
    color: ink,
  );

  /// Heading 1 · Gochi Hand 30/40 — page title.
  static TextStyle get h1 => TextStyle(
    fontFamily: fontDisplay,
    fontSize: 30,
    height: 40 / 30,
    color: ink,
  );

  /// Heading 2 · Gaegu Bold 22/30 — section title.
  static TextStyle get h2 => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    height: 30 / 22,
    color: ink,
  );

  /// Title · Gaegu Bold 18/26 — item and card titles.
  static TextStyle get title => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 18,
    height: 26 / 18,
    color: ink,
  );

  /// Body · Gaegu Regular 16/26 — letters, descriptions, forms.
  static TextStyle get body => TextStyle(
    fontFamily: fontBody,
    fontSize: 16,
    height: 26 / 16,
    color: ink,
  );

  /// Button · Gaegu Bold 16/24.
  static TextStyle get button => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    height: 24 / 16,
    color: onPrimary,
  );

  /// Navigation · Gaegu Bold 14/20 — bottom bar labels.
  static const TextStyle navigation = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 14,
    height: 20 / 14,
  );

  /// Caption · Gaegu Bold 14/21 — dates and metadata.
  static TextStyle get caption => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 14,
    height: 21 / 14,
    color: muted,
  );

  /// Code / sensitive text · system monospace 16/24.
  static TextStyle get mono => TextStyle(
    fontFamily: fontMono,
    fontSize: 16,
    height: 24 / 16,
    color: ink,
  );

  static TextStyle get listTitle => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.bold,
    fontSize: 14,
    color: ink,
  );
  static TextStyle get listSubtitle => TextStyle(
    fontFamily: fontBody,
    fontSize: 13,
    color: muted,
  );
  static TextStyle get sectionLabel => TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.bold,
    fontSize: 13,
    letterSpacing: 1,
    color: muted,
  );
}

/// Legacy global aliases used by existing code.
const gap = DuodleTheme.gap;
const smallGap = DuodleTheme.smallGap;
Color get paper => DuodleTheme.paper;
Color get sheet => DuodleTheme.sheet;
Color get ink => DuodleTheme.ink;
Color get muted => DuodleTheme.muted;
Color get clay => DuodleTheme.clay;
Color get line => DuodleTheme.line;
Color get sage => DuodleTheme.sage;
Color get blush => DuodleTheme.blush;
Color get honey => DuodleTheme.honey;
TextStyle get script => DuodleTheme.script;
