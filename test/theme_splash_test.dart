import 'dart:io';

import 'package:duodle/app/duodle_app.dart';
import 'package:duodle/app/router.dart';
import 'package:duodle/app/theme/app_colors.dart';
import 'package:duodle/app/theme/app_theme.dart';
import 'package:duodle/app/theme/theme_mode_provider.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/onboarding/onboarding_screen.dart';
import 'package:duodle/features/settings/settings_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/mock_backend.dart';

void main() {
  tearDown(() {
    AppColors.apply(Brightness.light);
  });

  test('light and dark themes use warm paper vs warm espresso palettes', () {
    final light = buildAppTheme(Brightness.light);
    final dark = buildAppTheme(Brightness.dark);

    expect(light.colorScheme.brightness, Brightness.light);
    expect(dark.colorScheme.brightness, Brightness.dark);
    expect(light.scaffoldBackgroundColor, const Color(0xFFFFF8EE));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF1B1613));
    expect(light.snackBarTheme.backgroundColor, DuodlePalette.light.inverseSurface);
    expect(dark.snackBarTheme.backgroundColor, DuodlePalette.dark.inverseSurface);

    AppColors.apply(Brightness.dark);
    expect(AppColors.isDark, isTrue);
    expect(DuodleTheme.background, DuodlePalette.dark.background);
    expect(DuodleTheme.ink, DuodlePalette.dark.ink);
    expect(paper, DuodlePalette.dark.background);

    AppColors.apply(Brightness.light);
    expect(AppColors.isDark, isFalse);
    expect(DuodleTheme.background, DuodlePalette.light.background);
    expect(DuodleTheme.ink, DuodlePalette.light.ink);
  });

  test('saveThemeMode and loadSavedThemeMode round-trip modes', () async {
    final temp = await Directory.systemTemp.createTemp('duodle-theme-test-');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    expect(await loadSavedThemeMode(root: temp), ThemeMode.system);
    for (final mode in ThemeMode.values) {
      await saveThemeMode(mode, root: temp);
      expect(await loadSavedThemeMode(root: temp), mode);
    }
  });

  testWidgets('SettingsScreen toggles dark mode and syncs AppColors', (
    tester,
  ) async {
    final backend = MockBackend();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(backend)],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: buildAppTheme(Brightness.light),
              darkTheme: buildAppTheme(Brightness.dark),
              themeMode: mode,
              themeAnimationDuration: Duration.zero,
              builder: (context, child) {
                AppColors.apply(Theme.of(context).brightness);
                return child!;
              },
              home: const SettingsScreen(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TAMPILAN'), findsOneWidget);
    expect(find.text('Sistem'), findsOneWidget);
    expect(find.text('Terang'), findsOneWidget);
    expect(find.text('Gelap'), findsOneWidget);

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(AppColors.isDark, isTrue);
    expect(DuodleTheme.background, DuodlePalette.dark.background);

    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();

    expect(AppColors.isDark, isFalse);
    expect(DuodleTheme.background, DuodlePalette.light.background);
  });

  testWidgets('BootstrapScreen shows app icon splash before routing', (
    tester,
  ) async {
    final backend = MockBackend();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(backend)],
        child: const DuodleApp(),
      ),
    );

    expect(find.byType(BootstrapScreen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/logo-duodle.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Duodle'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });
}
