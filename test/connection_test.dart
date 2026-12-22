import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:duodle/core/network/connection.dart';
import 'package:duodle/features/home/home_shell.dart';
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
    'Banner mengikuti perubahan koneksi dan pemeriksaan saat aplikasi kembali aktif',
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
          child: const MaterialApp(home: Scaffold(body: OfflineBanner())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada jaringan'), findsNothing);
      changes.add([ConnectivityResult.none]);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada jaringan'), findsOneWidget);
      monitor.pause();
      changes.add([ConnectivityResult.mobile]);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada jaringan'), findsOneWidget);
      monitor.resume();
      await tester.pumpAndSettle();
      expect(find.textContaining('Tidak ada jaringan'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(changes.hasListener, isFalse);
      unawaited(changes.close());
      await tester.pump();
    },
  );
}
