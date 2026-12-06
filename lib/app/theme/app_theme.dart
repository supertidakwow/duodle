import 'package:material_ui/material_ui.dart';

const paper = Color(0xfffff8ee);
const sheet = Color(0xfffffcf6);
const ink = Color(0xff382d28);
const muted = Color(0xff705d50);
const clay = Color(0xffa34e37);
const line = Color(0xffdbc8b4);
const sage = Color(0xffcbd3b1);
const blush = Color(0xffedc3ac);
const honey = Color(0xffefce84);
const script = TextStyle(fontFamily: 'Caveat', color: ink, height: 1.05);
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: clay,
    surface: sheet,
  ).copyWith(primary: clay, onPrimary: Colors.white, onSurface: ink);
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'DM Sans',
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    dividerColor: line,
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: sheet,
      indicatorColor: blush,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'DM Sans',
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: sheet,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
