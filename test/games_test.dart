import 'dart:math';

import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/network/connection.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/games/game_prompts.dart';
import 'package:duodle/features/games/game_shared.dart';
import 'package:duodle/features/games/tebak_coretan_screen.dart';
import 'package:duodle/features/games/telepati_coretan_screen.dart';
import 'package:duodle/features/games/titik_kotak_screen.dart';
import 'package:duodle/shared/widgets/notice_strip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/mock_backend.dart';

class _PreloadedSession extends SessionController {
  _PreloadedSession(super.backend, super.refresh, SessionState initial) {
    state = initial;
  }
}

class _FixedConnection extends ConnectionMonitor {
  _FixedConnection(NetworkStatus initial)
    : super(() async => const [], () async => false) {
    state = initial;
  }
}

Future<({UserProfile user, Couple couple})> _seedPaired(
  WidgetTester tester,
  MockBackend backend, {
  required String suffix,
}) async {
  late UserProfile user;
  late Couple couple;
  await tester.runAsync(() async {
    user = await backend.register(
      email: 'game-a-$suffix@duodle.test',
      password: 'password123',
      displayName: 'Dina',
    );
    final partner = await backend.register(
      email: 'game-b-$suffix@duodle.test',
      password: 'password123',
      displayName: 'Raka',
    );
    final invite = await backend.createInvite(user);
    await backend.acceptInvite(acceptor: partner, code: invite.code);
    couple = backend.coupleOf(user.id)!;
  });
  return (user: user, couple: couple);
}

Widget _appShell({
  required MockBackend backend,
  required UserProfile user,
  required Couple couple,
  required Widget child,
  NetworkStatus networkStatus = NetworkStatus.online,
}) {
  return ProviderScope(
    overrides: [
      backendProvider.overrideWithValue(backend),
      connectionProvider.overrideWith((_) => _FixedConnection(networkStatus)),
      sessionProvider.overrideWith(
        (ref) => _PreloadedSession(
          backend,
          ref.read(sessionRefreshProvider),
          SessionState(
            user: user,
            couple: couple,
            phase: SessionPhase.authenticated,
          ),
        ),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, appChild) => NoticeStrip(child: appChild!),
      home: child,
    ),
  );
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(430, 932);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapVisible(
  WidgetTester tester,
  Finder finder, {
  double delta = 150,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _drawStrokeOnPad(WidgetTester tester) async {
  final pad = find.byType(Listener).first;
  await tester.ensureVisible(pad);
  await tester.pumpAndSettle();
  final rect = tester.getRect(pad);
  final gesture = await tester.startGesture(rect.center - const Offset(30, 0));
  await gesture.moveTo(rect.center + const Offset(30, 20));
  await gesture.up();
  await tester.pump();
}

void main() {
  test('shuffledPrompts respects selected packs without duplicates', () {
    final subset = shuffledPrompts({PromptPack.habits}, Random(42));
    expect(subset.length, couplePromptPacks[PromptPack.habits]!.length);
    expect(subset.every((e) => e.pack == PromptPack.habits), isTrue);
    expect(subset.map((e) => e.text).toSet().length, subset.length);

    final fallback = shuffledPrompts(const {}, Random(7));
    final expectedTotal = couplePromptPacks.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    expect(fallback.length, expectedTotal);
  });

  testWidgets(
    'guardGameInternet shows top-bar NoticeStrip when offline for online games',
    (tester) async {
      final backend = MockBackend();
      final pair = await _seedPaired(tester, backend, suffix: 'guard');
      bool? onlineAllowed;
      bool? offlineAllowed;

      await tester.pumpWidget(
        _appShell(
          backend: backend,
          user: pair.user,
          couple: pair.couple,
          networkStatus: NetworkStatus.offline,
          child: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () {
                      onlineAllowed = guardGameInternet(
                        context,
                        ref,
                        requiresInternet: true,
                      );
                    },
                    child: const Text('Cek Online'),
                  ),
                  TextButton(
                    onPressed: () {
                      offlineAllowed = guardGameInternet(
                        context,
                        ref,
                        requiresInternet: false,
                      );
                    },
                    child: const Text('Cek Offline'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Cek Offline'));
      await tester.pump();
      expect(offlineAllowed, isTrue);
      expect(find.textContaining('Game ini butuh internet.'), findsNothing);

      await tester.tap(find.text('Cek Online'));
      await tester.pump();
      expect(onlineAllowed, isFalse);
      expect(
        find.text('Game ini butuh internet. Offline, tidak ada internet.'),
        findsOneWidget,
      );

      // Flush NoticeStrip's 3-second dismissal timer before teardown.
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets('Tebak Coretan happy path saves doodle and stamps round', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final backend = MockBackend();
    final pair = await _seedPaired(tester, backend, suffix: 'tebak');
    final initialCount = backend.doodlesOf(pair.couple, pair.user.id).length;

    await tester.pumpWidget(
      _appShell(
        backend: backend,
        user: pair.user,
        couple: pair.couple,
        child: const TebakCoretanScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('Mulai 5 ronde'));
    expect(find.text('Lihat soal'), findsOneWidget);

    await _tapVisible(tester, find.text('Lihat soal'));
    await _drawStrokeOnPad(tester);
    await _tapVisible(tester, find.text('Selesai gambar'));

    expect(find.text('Mulai tebak'), findsOneWidget);
    await _tapVisible(tester, find.text('Mulai tebak'));
    await _tapVisible(tester, find.text('Buka jawaban'));

    await _tapVisible(tester, find.text('Simpan ke Coretan'));
    expect(
      backend.doodlesOf(pair.couple, pair.user.id).length,
      initialCount + 1,
    );
    expect(find.text('Sudah tersimpan'), findsOneWidget);

    await _tapVisible(tester, find.text('Pas banget!'));
    expect(find.text('Ronde 2 / 5'), findsOneWidget);

    // Flush NoticeStrip's save confirmation timer.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('Telepati Coretan happy path compares side-by-side and stamps', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final backend = MockBackend();
    final pair = await _seedPaired(tester, backend, suffix: 'telepati');

    await tester.pumpWidget(
      _appShell(
        backend: backend,
        user: pair.user,
        couple: pair.couple,
        child: const TelepatiCoretanScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('Mulai 5 ronde'));
    await _tapVisible(tester, find.text('Mulai gambar'));

    await _drawStrokeOnPad(tester);
    await _tapVisible(tester, find.text('Selesai gambar'));

    expect(find.text('Serahkan HP ke Raka'), findsOneWidget);
    await _tapVisible(tester, find.text('Mulai gambar'));

    await _drawStrokeOnPad(tester);
    await _tapVisible(tester, find.text('Buka perbandingan'));

    expect(find.text('Dina'), findsOneWidget);
    expect(find.text('Raka'), findsOneWidget);

    await _tapVisible(tester, find.text('Sehati banget!'));
    expect(find.text('Ronde 2 / 5'), findsOneWidget);
  });

  testWidgets('Titik & Kotak captures a box, keeps turn, and supports undo', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final backend = MockBackend();
    final pair = await _seedPaired(tester, backend, suffix: 'titik');

    await tester.pumpWidget(
      _appShell(
        backend: backend,
        user: pair.user,
        couple: pair.couple,
        child: const TitikKotakScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final boardFinder = find.descendant(
      of: find.byType(AspectRatio),
      matching: find.byType(GestureDetector),
    );
    await tester.ensureVisible(boardFinder);
    await tester.pumpAndSettle();
    final rect = tester.getRect(boardFinder);
    final pad = rect.shortestSide * 0.1;
    final step = (rect.shortestSide - pad * 2) / 3;
    Offset atBoard(double dx, double dy) => rect.topLeft + Offset(dx, dy);

    // Claim all 4 edges around box (0, 0): top, bottom, left, right.
    await tester.tapAt(atBoard(pad + 0.5 * step, pad));
    await tester.pump();
    await tester.tapAt(atBoard(pad + 0.5 * step, pad + step));
    await tester.pump();
    await tester.tapAt(atBoard(pad, pad + 0.5 * step));
    await tester.pump();
    await tester.tapAt(atBoard(pad + step, pad + 0.5 * step));
    await tester.pump();

    expect(find.text('Dapat kotak! Main lagi'), findsOneWidget);
    expect(find.text('1 kotak'), findsOneWidget);

    await tester.ensureVisible(find.text('Urungkan'));
    await tester.pump();
    await tester.tap(find.text('Urungkan'));
    await tester.pump();

    expect(find.text('Dapat kotak! Main lagi'), findsNothing);
    expect(find.text('1 kotak'), findsNothing);
  });
}
