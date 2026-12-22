import 'dart:async';

import 'package:duodle/core/media/upload_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Offline dan restart mempertahankan antrean, pengiriman satu per satu',
    () async {
      final disk = [1, 2];
      final sent = <int>[];
      final first = Completer<void>();
      UploadQueue<int> worker() => UploadQueue(
        pending: () async => disk.toList(),
        send: (job) async {
          sent.add(job);
          if (job == 1) await first.future;
        },
        complete: (job) async {
          disk.remove(job);
        },
        notify: (_) {},
      );
      final old = worker();
      await old.drain();
      old.dispose();
      expect(sent, isEmpty);
      final queue = worker();
      addTearDown(queue.dispose);
      queue.setOnline(true);
      await Future<void>.delayed(Duration.zero);
      expect(sent, [1]);
      final pending = queue.drain();
      first.complete();
      await pending;
      await Future<void>.delayed(Duration.zero);
      expect(sent, [1, 2]);
      expect(disk, isEmpty);
    },
  );

  testWidgets(
    'Kegagalan sementara dicoba ulang tanpa menahan pekerjaan lainnya',
    (tester) async {
      final disk = [1, 2];
      final sent = <int>[];
      final queue = UploadQueue<int>(
        pending: () async => disk.toList(),
        send: (job) async {
          sent.add(job);
          if (sent.length == 1) throw TimeoutException('timeout');
        },
        complete: (job) async {
          disk.remove(job);
        },
        notify: (_) {},
      );
      queue.setOnline(true);
      await tester.pump();
      expect(disk, [1]);
      await tester.pump(const Duration(seconds: 4));
      expect(sent, [1, 2]);
      await tester.pump(const Duration(seconds: 1));
      expect(sent, [1, 2, 1]);
      expect(disk, isEmpty);
      queue.dispose();
    },
  );

  test('Logout menghentikan antrean tanpa menghapus pekerjaan yang belum dikonfirmasi', () async {
    final disk = [1, 2];
    final done = Completer<void>();
    final sent = <int>[];
    final queue = UploadQueue<int>(
      pending: () async => disk.toList(),
      send: (job) async {
        sent.add(job);
        await done.future;
      },
      complete: (job) async {
        disk.remove(job);
      },
      notify: (_) {},
    );
    queue.setOnline(true);
    await Future<void>.delayed(Duration.zero);
    queue.dispose();
    done.complete();
    await Future<void>.delayed(Duration.zero);
    expect(sent, [1]);
    expect(disk, [1, 2]);
  });
}
