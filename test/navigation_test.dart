import 'package:duodle/features/home/home_shell.dart';
import 'package:duodle/app/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'Five navigation destinations remain visible when switching pages',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (context, state, child) =>
                HomeShell(location: state.uri.path, child: child),
            routes: [
              for (final path in [
                '/home',
                '/memories',
                '/doodle',
                '/letters',
                '/us',
              ])
                GoRoute(
                  path: path,
                  builder: (_, state) =>
                      Center(child: Text('Page ${state.uri.path}')),
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: buildAppTheme(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final item in {
        'Kenangan': '/memories',
        'Coretan': '/doodle',
        'Surat': '/letters',
        'Kita': '/us',
        'Beranda': '/home',
      }.entries) {
        await tester.tap(find.text(item.key).last);
        await tester.pumpAndSettle();
        expect(find.text('Page ${item.value}'), findsOneWidget);
        // Pill nav keeps all five labels visible on every tab.
        for (final label in ['Beranda', 'Kenangan', 'Coretan', 'Surat', 'Kita']) {
          expect(find.text(label), findsWidgets, reason: label);
        }
      }
    },
  );
}
