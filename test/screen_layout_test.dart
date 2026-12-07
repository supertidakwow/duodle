import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duodle/app/theme/app_theme.dart';
import 'package:duodle/app/memories.dart';
import 'package:duodle/app/drawing.dart';
import 'package:duodle/features/auth/auth_screens.dart';
import 'package:duodle/features/home/home_screen.dart';
import 'package:duodle/features/home/home_shell.dart';
import 'package:duodle/features/home/widget_preview_screen.dart';
import 'package:duodle/features/letters/letters_screens.dart';
import 'package:duodle/features/mood/mood_sheet.dart';
import 'package:duodle/features/onboarding/onboarding_screen.dart';
import 'package:duodle/features/pairing/pairing_screens.dart';
import 'package:duodle/features/us/us_screen.dart';
import 'package:duodle/features/us/profile_screen.dart';
import 'package:duodle/features/us/settings_screens.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/core/data/mock_backend.dart';

class _Session extends SessionController {
  _Session(super.backend, SessionState initial) {
    state = initial;
  }
}

void main() {
  testWidgets('All redesigned screens render at phone and large-text sizes', (
    tester,
  ) async {
    final backend = MockBackend();
    final session = SessionController(backend);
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
    final album = Album()
      ..plans.addAll([
        ('Lihat laut yang belum pernah kita lihat', false),
        ('Kopi di tiga kafe berbeda', true),
      ]);
    album.events[DateUtils.dateOnly(DateTime.now())] = [
      'Makan malam di tempat pertama kali',
    ];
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
      '08-settings': const PrivacyScreen(),
      '08-notifications': const NotificationsScreen(),
      '09-memories': Scaffold(body: SafeArea(child: Memories(album))),
      '10-add-memory': const AddMemory(),
      '11-calendar': CalendarPage(album),
      '12-bucket-list': Plans(album),
      '13-canvas': const CanvasPage(),
      '14-gallery': Scaffold(body: SafeArea(child: DoodleGallery([]))),
      '16-widget': const WidgetPreviewScreen(),
      '17-profile': const ProfileScreen(),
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
              sessionProvider.overrideWith(
                (ref) => _Session(backend, session.state),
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
                home: switch (page.key) {
                  '04-home' => HomeShell(location: '/home', child: page.value),
                  '06-letters' || '06-detail' || '06-compose' => HomeShell(
                    location: '/letters',
                    child: page.value,
                  ),
                  '07-us' ||
                  '08-settings' ||
                  '08-notifications' ||
                  '17-profile' => HomeShell(location: '/us', child: page.value),
                  '09-memories' => HomeShell(
                    location: '/memories',
                    child: page.value,
                  ),
                  '14-gallery' => HomeShell(
                    location: '/doodle',
                    child: page.value,
                  ),
                  _ => page.value,
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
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
