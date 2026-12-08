import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

export 'app_spacing.dart' show AppSpacing;

/// Material 3 foundation customized with the Warm Doodle Scrapbook tokens.
/// Widgets consume tokens via the theme, never hardcoded colors per page.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    secondary: AppColors.olive,
    onSecondary: AppColors.ink,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    surfaceContainerHighest: AppColors.surfaceSecondary,
    onSurfaceVariant: AppColors.inkMuted,
    error: AppColors.error,
    onError: AppColors.onPrimary,
    outline: AppColors.outline,
    outlineVariant: AppColors.outlineDecorative,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: 'Gaegu',
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      displayColor: AppColors.ink,
      bodyColor: AppColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'GochiHand',
        fontSize: 26,
        fontWeight: FontWeight.w400,
        color: AppColors.ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      // Tab items must not carry a background: no pill indicator, transparent
      // overlay so only icon + label change on selection.
      indicatorColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.inkMuted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Gaegu',
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.inkMuted,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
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
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary, width: 1.5),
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
        foregroundColor: AppColors.primary,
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
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.inkMuted),
      labelStyle: const TextStyle(color: AppColors.ink),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.l,
        vertical: AppSpacing.m,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.outlineDecorative),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.outlineDecorative),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
        borderSide: const BorderSide(color: AppColors.outlineDecorative),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.outlineDecorative,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: TextStyle(
        fontFamily: 'Gaegu',
        fontSize: 15,
        color: AppColors.onPrimary,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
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
/// tokens). Widgets consume these tokens, never hardcoded values.
abstract final class DuodleTheme {
  // Fonts
  static const String fontDisplay = 'GochiHand';

  /// Pairing codes, errors and security text use the system monospace
  /// fallback (PRD-Design §4.2) — never the handwritten display face.
  static const String fontMono = 'monospace';
  static const String fontBody = 'Gaegu';

  // Colors
  static const Color paper = Color(0xFFFFF8EE);
  static const Color sheet = Color(0xFFFFFCF6);
  static const Color vanilla = Color(0xFFF4E6D3);
  static const Color background = paper;
  static const Color surface = sheet;
  static const Color surfaceSecondary = vanilla;
  static const Color clay = Color(0xFFA34E37);
  static const Color primary = clay;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color peach = Color(0xFFEAB49B);
  static const Color honey = Color(0xFFEBC47D);
  static const Color olive = Color(0xFFB5B89A);
  static const Color sage = Color(0xFFCBD3B1);
  static const Color blush = Color(0xFFEDC3AC);
  static const Color rose = Color(0xFFD9A49D);
  static const Color ink = Color(0xFF382D28);
  static const Color muted = Color(0xFF6F5B50);
  static const Color inkMuted = muted;
  static const Color line = Color(0xFFDBC8B4);
  static const Color outlineDecorative = line;
  static const Color outline = Color(0xFF8B7564);
  static const Color success = Color(0xFF426448);
  static const Color error = Color(0xFFA02F32);
  static const Color warning = Color(0xFF78531F);

  // Illustration/demo palette
  static const Color creamCard = Color(0xFFF1E5CE);
  static const Color oliveCard = Color(0xFFE2E5D2);
  static const Color butterCard = Color(0xFFF3DFB7);
  static const Color postcardInner1 = Color(0xFFE9DDBB);
  static const Color postcardInner2 = Color(0xFFECD2AC);
  static const Color leafDark = Color(0xFF647354);
  static const Color honeyDark = Color(0xFFAD741E);
  static const Color sageDark = Color(0xFF829174);
  static const Color forestDark = Color(0xFF596F5A);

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
  static const TextStyle script = TextStyle(
    fontFamily: fontDisplay,
    color: ink,
    height: 1.05,
  );

  /// Display · Gochi Hand 36/44 — anniversary, counter, headline.
  static const TextStyle display1 = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 36,
    height: 44 / 36,
    color: ink,
  );

  /// Heading 1 · Gochi Hand 30/40 — page title.
  static const TextStyle h1 = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 30,
    height: 40 / 30,
    color: ink,
  );

  /// Heading 2 · Gaegu Bold 22/30 — section title.
  static const TextStyle h2 = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    height: 30 / 22,
    color: ink,
  );

  /// Title · Gaegu Bold 18/26 — item and card titles.
  static const TextStyle title = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 18,
    height: 26 / 18,
    color: ink,
  );

  /// Body · Gaegu Regular 16/26 — letters, descriptions, forms.
  static const TextStyle body = TextStyle(
    fontFamily: fontBody,
    fontSize: 16,
    height: 26 / 16,
    color: ink,
  );

  /// Button · Gaegu Bold 16/24.
  static const TextStyle button = TextStyle(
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

  /// Caption · Gaegu Bold 13/20 — dates and metadata.
  static const TextStyle caption = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    height: 20 / 13,
    color: muted,
  );

  /// Code / sensitive text · system monospace 16/24.
  static const TextStyle mono = TextStyle(
    fontFamily: fontMono,
    fontSize: 16,
    height: 24 / 16,
    color: ink,
  );

  static const TextStyle listTitle = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.bold,
    fontSize: 14,
    color: ink,
  );
  static const TextStyle listSubtitle = TextStyle(
    fontFamily: fontBody,
    fontSize: 12,
    color: muted,
  );
  static const TextStyle sectionLabel = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.bold,
    fontSize: 12,
    letterSpacing: 1,
    color: muted,
  );
}

/// Legacy global aliases used by existing code.
const gap = DuodleTheme.gap;
const smallGap = DuodleTheme.smallGap;
const paper = DuodleTheme.paper;
const sheet = DuodleTheme.sheet;
const ink = DuodleTheme.ink;
const muted = DuodleTheme.muted;
const clay = DuodleTheme.clay;
const line = DuodleTheme.line;
const sage = DuodleTheme.sage;
const blush = DuodleTheme.blush;
const honey = DuodleTheme.honey;
const script = DuodleTheme.script;
