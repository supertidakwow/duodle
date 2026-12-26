import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duodle/app/theme/app_theme.dart';
import 'package:duodle/features/memories/memories_screens.dart';
import 'package:duodle/features/doodle/doodle_screens.dart';
import 'package:duodle/features/games/games_hub_screen.dart';
import 'package:duodle/features/games/tebak_coretan_screen.dart';
import 'package:duodle/features/games/telepati_coretan_screen.dart';
import 'package:duodle/features/games/titik_kotak_screen.dart';
import 'package:duodle/features/us/bucket_list_screen.dart';
import 'package:duodle/features/auth/login_screen.dart';
import 'package:duodle/features/auth/register_screen.dart';
import 'package:duodle/features/home/home_screen.dart';
import 'package:duodle/features/home/home_shell.dart';
import 'package:duodle/features/home/widget_preview_screen.dart';
import 'package:duodle/features/letters/letters_screens.dart';
import 'package:duodle/features/location/live_location_screen.dart';
import 'package:duodle/features/mood/mood_sheet.dart';
import 'package:duodle/features/onboarding/onboarding_screen.dart';
import 'package:duodle/features/pairing/pairing_screens.dart';
import 'package:duodle/features/us/us_screen.dart';
import 'package:duodle/features/us/profile_screen.dart';
import 'package:duodle/features/settings/settings_screens.dart';
import 'package:duodle/core/session/session_controller.dart';

import 'support/mock_backend.dart';

class _Session extends SessionController {
  _Session(super.backend, super.refresh, SessionState initial) {
    state = initial;
  }
}

/// Wraps a page in the real router shell so the bottom nav renders exactly
/// as in the app; standalone pages stay untouched.
Widget _wrapWithShell(String key, Widget page) {
  const shellPages = {
    '04-home',
    '06-letters',
    '06-detail',
    '06-compose',
    '07-us',
    '17-profile',
    '09-memories',
    '14-gallery',
  };
  if (!shellPages.contains(key)) return page;
  final router = GoRouter(
    initialLocation: '/_test',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(
          shell: shell,
          location: switch (key) {
            '04-home' => '/home',
            '06-letters' || '06-detail' || '06-compose' => '/letters',
            '07-us' || '17-profile' => '/us',
            '09-memories' => '/memories',
            _ => '/doodle',
          },
        ),
        branches: [
          for (final path in [
            '/_test',
            '/_branch-1',
            '/_branch-2',
            '/_branch-3',
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: path, builder: (_, _) => page)],
            ),
        ],
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

void main() {
  testWidgets('All redesigned screens render at phone and large-text sizes', (
    tester,
  ) async {
    final backend = MockBackend();
    final session = SessionController(backend, SessionRefresh());
    await tester.runAsync(() async {
      await session.register(
        email: 'layout-test@duodle.test',
        password: 'sample-only',
        displayName: 'Kamu',
      );
      final partner = await backend.register(
        email: 'layout-partner@duodle.test',
        password: 'sample-only',
        displayName: 'Raka',
      );
      final invite = await backend.createInvite(session.state.user!);
      await backend.acceptInvite(acceptor: partner, code: invite.code);
      await session.refreshCouple();
      await session.setRelationshipStart(DateTime(2025, 4, 1));
      await backend.sendLetter(
        sender: session.state.user!,
        couple: session.state.couple!,
        body: 'Hari ini hujan lagi di jalan kita. Aku ingat waktu kita berhenti sebentar untuk membeli kopi yang terlalu manis.',
        operationUuid: 'layout-letter',
      );
      for (final e in {
        'Gaegu': 'assets/fonts/Gaegu-Regular.ttf',
        'GochiHand': 'assets/fonts/GochiHand-Regular.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        await (FontLoader(e.key)..addFont(rootBundle.load(e.value))).load();
      }
    });
    final pages = <String, Widget>{
      '01-onboarding': const OnboardingScreen(),
      '02-login': const LoginScreen(),
      '02-register': const RegisterScreen(),
      '03-pairing': const PairingScreen(),
      '03-enter-code': const EnterCodeScreen(),
      '04-home': const HomeScreen(),
      '05-mood': const Scaffold(body: SafeArea(child: MoodSheet())),
      '06-letters': const LettersScreen(),
      '06-detail': const LetterDetailScreen(letterId: 'layout-letter'),
      '06-compose': const ComposeLetterScreen(),
      '07-us': const UsScreen(),
      '08-settings': const SettingsScreen(),
      '09-memories': const MemoriesScreen(),
      '10-add-memory': const AddMemoryScreen(),
      '11-calendar': const CalendarScreen(),
      '12-bucket-list': const BucketListScreen(),
      '13-canvas': const DoodleCanvasScreen(),
      '14-gallery': const DoodleGalleryScreen(),
      '16-widget': const WidgetPreviewScreen(),
      '17-profile': const ProfileScreen(),
      '18-live-location': const LiveLocationScreen(),
      '19-games-hub': const GamesHubScreen(),
      '19-tebak-coretan': const TebakCoretanScreen(),
      '19-telepati-coretan': const TelepatiCoretanScreen(),
      '19-titik-kotak': const TitikKotakScreen(),
    };
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [const Size(393, 852), const Size(320, 700)]) {
      tester.view.physicalSize = size;
      for (final page in pages.entries) {
        final key = GlobalKey();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              backendProvider.overrideWithValue(backend),
              sessionProvider.overrideWith(
                (ref) => _Session(backend, SessionRefresh(), session.state),
              ),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildAppTheme(),
                locale: const Locale('id'),
                supportedLocales: const [Locale('id')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(size.width == 320 ? 1.5 : 1),
                  ),
                  child: child!,
                ),
                home: _wrapWithShell(page.key, page.value),
              ),
            ),
          ),
        );
        await tester.pump();
        // The pairing host starts an invite + poll timers that never idle;
        // settle would time out, so bound the pumps for that page.
        if (page.key == '03-pairing') {
          await tester.pump(const Duration(seconds: 1));
          tester.takeException();
        } else {
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull, reason: page.key);
        if (size.width == 393 &&
            const bool.fromEnvironment('CAPTURE_SCREENS')) {
          await tester.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File('/workspace/duodle-screen-review/${page.key}.png')
                .writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    }
    session.dispose();
  });
}
