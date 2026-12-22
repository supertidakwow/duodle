import 'dart:io';
import 'dart:typed_data';

import 'package:duodle/core/media/media_engines.dart';
import 'package:duodle/engine_demo.dart' as demo;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:krippgc_flutter/krippgc_flutter.dart' show BridgeError;

void main() {
  testWidgets('Demo menampilkan tombol galeri sebelum memuat Rust', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: demo.EngineDemo()));
    await tester.pumpAndSettle();
    expect(find.text('Pilih foto dari galeri'), findsOneWidget);
  });
  test('Flutter memanggil Kompak dan KripPGC untuk Alice dan Bob', () async {
    final dir = await Directory.systemTemp.createTemp('duodle-test-');
    addTearDown(() => dir.delete(recursive: true));
    File file(String name) => File.fromUri(dir.uri.resolve(name));
    final api = await MediaEngines.load();
    expect(await MediaEngines.load(), same(api));
    final password = Uint8List.fromList('test only'.codeUnits);
    final alice = await api.createIdentity(password);
    final bob = await api.createIdentity(password);
    final source = File(
      '../kompak-engine/bindings/flutter/rust/tests/orientation.jpg',
    );
    final original = await source.readAsBytes();
    final sealed = await api.sealPhoto(
      source: source,
      privateRoot: dir,
      verifiedRecipients: [alice.publicKey, bob.publicKey],
    );
    expect(sealed.format, 'webp');
    expect(sealed.capturedAt, '2024-03-21T09:36:42');
    expect(sealed.photo.envelopes, hasLength(2));
    expect(await source.readAsBytes(), original);
    expect(await dir.list().length, 1);
    expect(await sealed.directory.list().length, 2);
    Future<void> open(SealedFile item, int index, String out) => api.open(
      payload: item.payload,
      envelope: item.envelopes[index],
      encryptedIdentity: bob.encryptedIdentity,
      password: password,
      destination: file(out),
    );
    await expectLater(
      open(sealed.photo, 0, 'wrong'),
      throwsA(BridgeError.authentication),
    );
    expect(await file('wrong').exists(), isFalse);
    for (final item in [sealed.photo, sealed.thumbnail]) {
      final name = item == sealed.photo ? 'full' : 'thumb';
      expect(
        String.fromCharCodes((await item.payload.readAsBytes()).take(4)),
        'KPGF',
      );
      await open(item, 1, name);
      final data = await file(name).readAsBytes();
      expect(String.fromCharCodes(data.sublist(8, 12)), 'WEBP');
    }
    expect(await file('full').length(), sealed.selectedBytes);
    final damaged = await sealed.photo.payload.readAsBytes();
    damaged.last ^= 1;
    await sealed.photo.payload.writeAsBytes(damaged);
    await expectLater(
      open(sealed.photo, 1, 'damaged'),
      throwsA(BridgeError.authentication),
    );
    expect(await file('damaged').exists(), isFalse);
    // A failure after photo preparation must remove the entire operation.
    final before = await dir.list().length;
    await expectLater(
      api.sealPhoto(
        source: source,
        privateRoot: dir,
        verifiedRecipients: [alice.publicKey, alice.publicKey],
      ),
      throwsA(BridgeError.format),
    );
    expect(await dir.list().length, before);
  });
}
