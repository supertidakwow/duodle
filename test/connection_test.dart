import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:duodle/core/network/connection.dart';
import 'package:duodle/shared/widgets/notice_strip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'Tanpa jaringan tidak mengirim probe dan Wi-Fi saja belum menjamin online',
    () async {
      var calls = 0;
      final monitor = ConnectionMonitor(
        () async => [ConnectivityResult.none],
        () async => ++calls > 1,
      );
      addTearDown(monitor.dispose);
      await monitor.refresh();
      expect(monitor.state, NetworkStatus.offline);
      expect(calls, 0);
      await monitor.refresh([ConnectivityResult.wifi]);
      expect(monitor.state, NetworkStatus.unreachable);
      await monitor.refresh([
        ConnectivityResult.wifi,
        ConnectivityResult.mobile,
      ]);
      expect(monitor.state, NetworkStatus.online);
    },
  );

  test('Hasil probe yang terlambat tidak menimpa status offline', () async {
    final result = Completer<bool>();
    final monitor = ConnectionMonitor(() async => [], () => result.future);
    addTearDown(monitor.dispose);
    final pending = monitor.refresh([ConnectivityResult.mobile]);
    await monitor.refresh([ConnectivityResult.none]);
    result.complete(true);
    await pending;
    expect(monitor.state, NetworkStatus.offline);
  });

  testWidgets(
    'Strip tipis hilang otomatis dan muncul lagi saat koneksi pulih',
    (tester) async {
      final changes = StreamController<List<ConnectivityResult>>();
      final monitor = ConnectionMonitor(
        () async => [ConnectivityResult.wifi],
        () async => true,
      );
      monitor.start(changes.stream);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [connectionProvider.overrideWith((_) => monitor)],
          child: const MaterialApp(
            home: NoticeStrip(child: Scaffold(body: Text('Konten'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Offline, tidak ada internet'), findsNothing);
      expect(find.text('Koneksi kembali'), findsNothing);
      final position = tester.getTopLeft(find.text('Konten'));
      final offline = find.text('Offline, tidak ada internet');
      changes.add([ConnectivityResult.none]);
      await tester.pumpAndSettle();
      expect(offline, findsOneWidget);
      expect(tester.getTopLeft(offline).dy, lessThan(10));
      expect(tester.getTopLeft(find.text('Konten')), position);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(offline, findsNothing);
      changes.add([ConnectivityResult.none]);
      await tester.pumpAndSettle();
      expect(offline, findsNothing);
      monitor.pause();
      changes.add([ConnectivityResult.mobile]);
      await tester.pumpAndSettle();
      expect(find.text('Koneksi kembali'), findsNothing);
      monitor.resume();
      await tester.pumpAndSettle();
      expect(find.text('Koneksi kembali'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Koneksi kembali'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(changes.hasListener, isFalse);
      unawaited(changes.close());
      await tester.pump();
    },
  );

  testWidgets('Pesan terbaru mengganti pesan sebelumnya di atas navigator', (
    tester,
  ) async {
    final monitor = ConnectionMonitor(() async => [], () async => true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [connectionProvider.overrideWith((_) => monitor)],
        child: MaterialApp(
          builder: (_, child) => NoticeStrip(child: child!),
          home: const Scaffold(body: Text('Halaman')),
        ),
      ),
    );
    final page = tester.element(find.text('Halaman'));
    NoticeStrip.show(page, 'Kode disalin.');
    await tester.pumpAndSettle();
    expect(find.text('Kode disalin.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    NoticeStrip.show(page, 'Nama tersimpan.');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Kode disalin.'), findsNothing);
    expect(find.text('Nama tersimpan.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Nama tersimpan.'), findsNothing);
  });
}
