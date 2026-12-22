import 'dart:io';
import 'dart:typed_data';

import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/media/b2_upload.dart';
import 'package:duodle/core/media/memory_vault.dart';
import 'package:duodle/core/media/media_engines.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Antrean di disk hanya mengirim KPGF versi terpilih dan Bob bisa membukanya', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    FlutterSecureStorage.setMockInitialValues({});
    final root = await Directory.systemTemp.createTemp('shared-');
    addTearDown(() => root.delete(recursive: true));
    MemoryVault alice() => MemoryVault('alice', 'room', root: root);
    final original = await File(
      '../kompak-engine/bindings/flutter/rust/tests/orientation.jpg',
    ).readAsBytes();
    final memory = Memory(
      id: 'a',
      coupleId: 'room',
      authorId: 'alice',
      authorName: 'Alice',
      memoryDate: DateTime(2026),
      title: 'Kenangan Alice',
      photos: [original],
    );
    await alice().write(memory);
    expect(await alice().pending(), isEmpty);
    await alice().write(memory, share: true);
    final job = (await alice().pending()).single;
    expect(mediaUuid(job.digest), hasLength(36));
    expect(await alice().pending(), [job]);
    expect(await MemoryVault('bob', 'room', root: root).pending(), isEmpty);
    expect(await MemoryVault('alice', 'other', root: root).pending(), isEmpty);
    final api = await MediaEngines.load();
    final password = Uint8List.fromList('test'.codeUnits);
    final bob = await api.createIdentity(password);
    final upload = await alice().prepareUpload(job, bob.publicKey);
    expect(upload.ciphertext.take(5), [75, 80, 71, 70, 1]);
    expect(upload.owner, isNot(upload.partner));
    final payload = await File.fromUri(root.uri.resolve('remote.kpgf'))
        .writeAsBytes(upload.ciphertext);
    final output = File.fromUri(root.uri.resolve('bob'));
    await api.open(
      payload: payload,
      envelope: upload.partner,
      encryptedIdentity: bob.encryptedIdentity,
      password: password,
      destination: output,
    );
    expect(
      String.fromCharCodes((await output.readAsBytes()).take(250)),
      contains('Kenangan Alice'),
    );
    await alice().write(memory, share: true);
    final newer = (await alice().pending()).single;
    expect(await alice().current(job), false);
    await alice().complete(job);
    expect(await alice().pending(), [newer]);
    await alice().write(memory);
    expect(await alice().pending(), isEmpty);
    await alice().write(memory, share: true);
    final valid = (await alice().pending()).single;
    final record = await root
        .list(recursive: true)
        .firstWhere((entry) => entry.path.endsWith('/a.memory'));
    final broken = (id: 'broken', digest: job.digest);
    final folder = record.parent.uri;
    await File.fromUri(folder.resolve('broken.memory')).writeAsBytes([0]);
    await File.fromUri(folder.resolve('broken.${job.digest}.upload')).create();
    expect(await alice().pending(), unorderedEquals([broken, valid]));
    await expectLater(alice().current(broken), throwsFormatException);
    await alice().complete(broken);
    await alice().remove(memory.id);
    expect(await alice().pending(), isEmpty);
  });
}
