import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:duodle/app/duodle_app.dart';
import 'package:duodle/core/data/mock_backend.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/mood/mood_sheet.dart';

/// Seeds a real MockBackend user with an active couple, then overrides the
/// sessionProvider with that state so the test starts inside /home — the
/// same seam screen_layout_test.dart uses.
class _Session extends SessionController {
  _Session(super.backend, super.refresh, SessionState initial) {
    state = initial;
  }
}

SessionState _pairedSession(MockBackend backend, SessionController session) {
  return session.state;
}

void main() {
  testWidgets(
    'A small-screen journal session keeps mood, letters and sketches across tabs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() async {
        for (final e in {'Gaegu': 'Gaegu-Regular', 'GochiHand': 'GochiHand-Regular'}.entries) {
          await (FontLoader(
            e.key,
          )..addFont(rootBundle.load('assets/fonts/${e.value}.ttf'))).load();
        }
      });

      // ── Seed an authenticated, paired session on the real backend ────────
      final backend = MockBackend();
      final session = SessionController(backend, SessionRefresh());
      await tester.runAsync(() async {
        await session.register(
          email: 'journal-test@duodle.test',
          password: 'sample-only',
          displayName: 'Kamu',
        );
        final partner = await backend.register(
          email: 'journal-partner@duodle.test',
          password: 'sample-only',
          displayName: 'Raka',
        );
        final invite = await backend.createInvite(session.state.user!);
        await backend.acceptInvite(acceptor: partner, code: invite.code);
        await session.refreshCouple();
      });
      final initialState = _pairedSession(backend, session);
      expect(initialState.isPaired, isTrue);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(backend),
            sessionProvider.overrideWith(
              (ref) => _Session(backend, SessionRefresh(), initialState),
            ),
          ],
          child: const DuodleApp(),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder.last);
        await tester.tap(finder.last);
        await tester.pumpAndSettle();
      }

      // The router guard lands the paired session straight on /home.
      expect(find.text('Halo, kalian!'), findsOneWidget);

      // ── Mood: open the sheet from the "Kamu" card, pick Tenang, save ────
      await tap(find.text('Kamu'));
      expect(find.text('Suasana hari ini'), findsAtLeastNWidgets(2));
      await tap(find.text('Tenang'));
      // The mood sheet content (~659 dp) overflows the 800 dp window: the
      // Simpan button lands under the capsule navbar (y≈750–770), so a tap
      // there hits the navbar icon instead. Drag the sheet's scrollable up
      // to bring the button above the navbar.
      final scrollable = find
          .descendant(
            of: find.byType(MoodSheet),
            matching: find.byType(Scrollable),
          )
          .last;
      await tester.drag(scrollable, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      // The saved mood is now visible on Beranda.
      expect(find.text('Tenang'), findsOneWidget);

      // ── Letter: Surat tab → compose → Kirim surat → back to the list ────
      await tap(find.text('Surat'));
      await tap(find.text('Tulis surat pertama'));
      await tester.enterText(find.byType(TextField), 'Sampai besok');
      await tester.pump();
      await tap(find.text('Kirim surat'));
      await tester.pumpAndSettle();
      // Back on /letters, the sent letter is listed with its body preview.
      expect(find.text('Sampai besok'), findsOneWidget);

      // ── Doodle: center Coretan action → draw → Simpan → gallery ─────────
      await tap(find.bySemanticsLabel('Coretan'));
      expect(find.text('Coretan'), findsOneWidget);
      // Draw one stroke across the paper surface (between header and CTAs).
      final gesture = await tester.startGesture(const Offset(80, 350));
      await gesture.moveBy(const Offset(120, -80));
      await gesture.moveBy(const Offset(60, 120));
      await gesture.up();
      await tester.pumpAndSettle();
      await tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      // Committing replaces the canvas with the gallery (NAV-03).
      expect(find.text('Galeri coretan'), findsOneWidget);
      // Back to the branch the canvas was opened from (Beranda).
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // ── Bucket list: Kita tab → Bucket List tile → Tambah impian ────────
      await tap(find.text('Kita'));
      await tap(find.text('Bucket List'));
      expect(find.text('Bucket List'), findsWidgets);
      await tap(find.bySemanticsLabel('Tambah impian'));
      // The editor sheet opens with its own "Tambah impian" title, so the
      // affordance label and the title now both exist.
      expect(find.text('Tambah impian'), findsAtLeastNWidgets(1));
      await tester.enterText(find.byType(TextField), 'Jalan pagi');
      await tester.pump();
      await tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Jalan pagi'), findsOneWidget);

      // ── Persistence across tabs: everything survives round trips ────────
      // The bucket list is outside the shell (no navbar): back to Kita first.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(find.text('Kenangan'));
      expect(find.text('Kenangan'), findsWidgets);
      await tap(find.text('Beranda'));
      // Mood from the start of the session is still on the home cards.
      expect(find.text('Tenang'), findsOneWidget);
      await tap(find.text('Surat'));
      expect(find.text('Sampai besok'), findsOneWidget);
    },
  );
}
