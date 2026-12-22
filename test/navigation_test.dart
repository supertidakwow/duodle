import 'support/mock_backend.dart';

import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/home/home_shell.dart';
import 'package:duodle/app/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'Four tabs stay visible while switching and Coretan pushes the canvas',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) =>
                HomeShell(shell: shell, location: state.uri.path),
            branches: [
              for (final path in ['/home', '/memories', '/letters', '/us'])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: path,
                      builder: (_, state) =>
                          Center(child: Text('Page ${state.uri.path}')),
                    ),
                  ],
                ),
            ],
          ),
          GoRoute(
            path: '/doodle',
            builder: (_, state) =>
                Scaffold(body: Center(child: Text('Page /doodle'))),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [backendProvider.overrideWithValue(MockBackend())],
          child: MaterialApp.router(
            theme: buildAppTheme(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final item in {
        'Kenangan': '/memories',
        'Surat': '/letters',
        'Kita': '/us',
        'Beranda': '/home',
      }.entries) {
        await tester.tap(find.text(item.key).last);
        await tester.pumpAndSettle();
        expect(find.text('Page ${item.value}'), findsOneWidget);
        // Pill nav keeps all four labels visible on every tab.
        for (final label in ['Beranda', 'Kenangan', 'Surat', 'Kita']) {
          expect(find.text(label), findsWidgets, reason: label);
        }
      }
      // Coretan is an ACTION, not a tab: it pushes the canvas over the
      // current branch (NAV-02/NAV-03). The center action is the terracotta
      // pencil disc (DS-04) — icon only, so target the pencil icon.
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Page /doodle'), findsOneWidget);
    },
  );
}
