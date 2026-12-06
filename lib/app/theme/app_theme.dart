import 'package:material_ui/material_ui.dart';

/// Single reusable theme class for every dart file.
/// Colors, fonts, text styles, spacing and the Material ThemeData are all
/// exposed as static const so widgets never hardcode values (PRD-Design
/// section 4 tokens; PRD-Design section 9: widgets consume tokens).
abstract final class DuodleTheme {
  // ── Fonts ────────────────────────────────────────────────────────────────
  static const String fontDisplay = 'Gaegu'; // handwritten titles
  static const String fontBody = 'GochiHand'; // body / UI text

  // ── Colors (PRD-Design section 4.1) ─────────────────────────────────────
  // Surfaces
  static const Color paper = Color(0xFFFFF8EE); // Warm Paper (background)
  static const Color sheet = Color(0xFFFFFCF6); // Porcelain Paper (cards)
  static const Color vanilla = Color(0xFFF4E6D3); // sections, chips
  // Legacy aliases kept so existing demo code compiles unchanged.
  static const Color background = paper;
  static const Color surface = sheet;
  static const Color surfaceSecondary = vanilla;

  // Primary & accents
  static const Color clay = Color(0xFFA34E37); // Terracotta (CTA)
  static const Color primary = clay;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color peach = Color(0xFFEAB49B); // Dusty Peach
  static const Color honey = Color(0xFFEFCE84);
  static const Color olive = Color(0xFFB5B89A); // Soft Olive
  static const Color sage = Color(0xFFCBD3B1);
  static const Color blush = Color(0xFFEDC3AC); // Rose Clay
  static const Color rose = Color(0xFFD9A49D);

  // Ink
  static const Color ink = Color(0xFF382D28); // Coffee Ink
  static const Color muted = Color(0xFF6F5B50); // Muted Ink
  static const Color inkMuted = muted;

  // Lines
  static const Color line = Color(0xFFDBC8B4); // decorative paper lines
  static const Color outlineDecorative = line;
  static const Color outline = Color(0xFF8B7564); // functional borders

  // Status
  static const Color success = Color(0xFF426448);
  static const Color error = Color(0xFFA02F32);
  static const Color warning = Color(0xFF78531F);

  // Demo/illustration extras (postcard, album, doodle palette)
  static const Color creamCard = Color(0xFFF1E5CE);
  static const Color oliveCard = Color(0xFFE2E5D2);
  static const Color butterCard = Color(0xFFF3DFB7);
  static const Color postcardInner1 = Color(0xFFE9DDBB);
  static const Color postcardInner2 = Color(0xFFECD2AC);
  static const Color leafDark = Color(0xFF647354);
  static const Color honeyDark = Color(0xFFAD741E);
  static const Color sageDark = Color(0xFF829174);
  static const Color forestDark = Color(0xFF596F5A);

  // ── Spacing (PRD-Design section 4.3) ────────────────────────────────────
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

  /// Legacy gap widgets used by demo code.
  static const SizedBox gap = SizedBox(height: l);
  static const SizedBox smallGap = SizedBox(height: s);

  // ── Text styles (PRD-Design section 4.2) ────────────────────────────────
  /// Handwritten accent — short titles only, never body/input/error.
  static const TextStyle script = TextStyle(
    fontFamily: fontDisplay,
    color: ink,
    height: 1.05,
  );

  /// Anniversary / emotional headline — 36/44
  static const TextStyle display1 = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 36,
    height: 44 / 36,
    color: ink,
  );

  /// Page title — 30/38
  static const TextStyle h1 = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 30,
    height: 38 / 30,
    color: ink,
  );

  /// Section heading — 22/28
  static const TextStyle h2 = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 22,
    height: 28 / 22,
    color: ink,
  );

  /// Card / item title — 18/24
  static const TextStyle title = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w600,
    fontSize: 18,
    height: 24 / 18,
    color: ink,
  );

  /// Body text — 16/24
  static const TextStyle body = TextStyle(
    fontFamily: fontBody,
    fontSize: 16,
    height: 24 / 16,
    color: ink,
  );

  /// Dates and metadata — 12.5/18
  static const TextStyle caption = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w600,
    fontSize: 12.5,
    height: 18 / 12.5,
    color: muted,
  );

  /// CTA / button — 16/22 bold
  static const TextStyle button = TextStyle(
    fontFamily: fontBody,
    fontWeight: FontWeight.w700,
    fontSize: 16,
    height: 22 / 16,
  );

  // ── ThemeData ─────────────────────────────────────────────────────────────
  /// Material 3 foundation customized with Warm Doodle Scrapbook tokens.
  static ThemeData theme() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: clay,
      onPrimary: onPrimary,
      secondary: olive,
      onSecondary: ink,
      surface: sheet,
      onSurface: ink,
      surfaceContainerHighest: vanilla,
      onSurfaceVariant: muted,
      error: error,
      onError: onPrimary,
      outline: outline,
      outlineVariant: line,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: paper,
      fontFamily: fontBody,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        displayColor: ink,
        bodyColor: ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: sheet,
        indicatorColor: peach,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? clay
                : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontBody,
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? clay
                : muted,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: clay,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: xl),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(inputRadius),
          ),
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: clay,
          side: const BorderSide(color: clay, width: 1.5),
          minimumSize: const Size(0, minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: xl),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(inputRadius),
          ),
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: clay,
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: sheet,
        hintStyle: const TextStyle(color: muted),
        labelStyle: const TextStyle(color: ink),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: l,
          vertical: m,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: clay, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: error),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: TextStyle(
          fontFamily: fontBody,
          fontSize: 15,
          color: onPrimary,
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(cardRadius)),
        ),
        showDragHandle: true,
      ),
    );
  }
}

/// Backwards-compatible global aliases for existing code.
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
const gap = DuodleTheme.gap;
const smallGap = DuodleTheme.smallGap;

/// Backwards-compatible theme builder.
ThemeData buildAppTheme() => DuodleTheme.theme();
