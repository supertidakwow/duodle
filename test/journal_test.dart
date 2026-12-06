import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:duodle/app/duodle_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
      await tester.pumpWidget(const ProviderScope(child: DuodleApp()));
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final target = find.text(label).last;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Jelajahi jurnal contoh');
      await tap('Pilih suasana hatimu');
      await tap('Tenang');
      await tap('Simpan suasana hati');
      expect(find.text('Tenang'), findsOneWidget);
      await tap('Surat kecil');
      await tap('Tulis surat');
      await tester.enterText(find.byType(EditableText), 'Sampai besok');
      await tester.pump();
      await tap('Simpan surat');
      await tap('Sampai besok');
      expect(find.text('Tersimpan di sesi contoh'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('Doodle');
      await tap('Mulai menggambar');
      await tester.dragFrom(const Offset(70, 240), const Offset(80, 50));
      await tester.pumpAndSettle();
      await tap('Simpan coretan');
      expect(find.text('Galeri doodle'), findsOneWidget);
      await tap('Kenangan');
      await tap('Daftar impian');
      await tap('Tambah impian');
      await tester.enterText(find.byType(EditableText), 'Jalan pagi');
      await tester.pump();
      await tap('Simpan');
      expect(find.text('Jalan pagi'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap('Beranda');
      expect(find.text('Tenang'), findsOneWidget);
    },
  );
}
