import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:duodle/app/duodle_app.dart';
import 'package:duodle/app/theme/app_theme.dart';

void main() {
  testWidgets('Onboarding shows headline and CTA', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: DuodleApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('A little world,'), findsOneWidget);
    expect(find.text('drawn by two.'), findsOneWidget);
    expect(find.text('Mulai'), findsOneWidget);
  });

  testWidgets('App theme uses warm paper background', (tester) async {
    final theme = buildAppTheme();
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFFF8EE));
    expect(theme.colorScheme.primary, const Color(0xFFA34E37));
  });
}
