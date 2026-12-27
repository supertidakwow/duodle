import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _fileName = 'theme_mode.txt';

Future<File> _themeFile(Directory? root) async {
  final dir = root ?? await getApplicationSupportDirectory();
  return File.fromUri(dir.uri.resolve(_fileName));
}

Future<ThemeMode> loadSavedThemeMode({Directory? root}) async {
  try {
    final file = await _themeFile(root);
    if (!await file.exists()) return ThemeMode.system;
    return switch ((await file.readAsString()).trim()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  } catch (_) {
    return ThemeMode.system;
  }
}

Future<void> saveThemeMode(ThemeMode mode, {Directory? root}) async {
  try {
    final file = await _themeFile(root);
    await file.parent.create(recursive: true);
    await file.writeAsString(mode.name, flush: true);
  } catch (_) {
    // Ignore persistence errors in restricted environments/tests.
  }
}

final initialThemeModeProvider = Provider<ThemeMode>((_) => ThemeMode.system);

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(initialThemeModeProvider);

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await saveThemeMode(mode);
  }
}
