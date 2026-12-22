import 'package:duodle/main.dart' show MissingConfiguration;

import 'support/mock_backend.dart';

import 'package:duodle/core/session/session_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:duodle/app/duodle_app.dart';
import 'package:duodle/app/theme/app_theme.dart';

void main() {
  testWidgets('Build tanpa env menampilkan petunjuk konfigurasi', (
    tester,
  ) async {
    await tester.pumpWidget(const MissingConfiguration());
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
  });
  testWidgets('Onboarding shows headline and CTA', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(MockBackend())],
        child: const DuodleApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Satu ruang kecil,\ndua orang di dalamnya.'),
      findsOneWidget,
    );
    expect(find.text('Mulai'), findsOneWidget);
  });

  testWidgets('App theme uses warm paper background', (tester) async {
    final theme = buildAppTheme();
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFFF8EE));
    expect(theme.colorScheme.primary, const Color(0xFFA34E37));
  });
}
