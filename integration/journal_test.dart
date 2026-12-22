import 'dart:convert';
import 'dart:io';

import 'package:duodle/core/data/local_journal.dart';
import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/media/memory_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Kenangan terenkripsi bertahan setelah sesi baru dan dipisahkan per akun dan ruang', () async {
    // Flutter test runs here from integration/ rather than test/.
    // ignore: invalid_use_of_visible_for_testing_member
    FlutterSecureStorage.setMockInitialValues({});
    final root = await Directory.systemTemp.createTemp('vault-test-');
    addTearDown(() => root.delete(recursive: true));
    const user = UserProfile(
      id: 'alice',
      displayName: 'Alice',
      email: 'alice@example.com',
    );
    const couple = Couple(id: 'room', state: CoupleState.active);
    MemoryVault vault() => MemoryVault('alice', 'room', root: root);
    final journal = LocalJournal(vault());
    final photo = await File(
      '../kompak-engine/bindings/flutter/rust/tests/orientation.jpg',
    ).readAsBytes();
    final item = await journal.addMemory(
      author: user,
      couple: couple,
      memoryDate: DateTime(2026),
      caption: 'catatan rahasia',
      photos: [photo, photo],
    );
    final record = await root
        .list(recursive: true)
        .where((e) => e is File)
        .cast<File>()
        .single;
    final data = await record.readAsBytes();
    expect(latin1.decode(data), isNot(contains('catatan rahasia')));
    expect(latin1.decode(data), contains('KPGF'));
    expect(latin1.decode(data), contains('KPGE'));
    expect(await MemoryVault('bob', 'room', root: root).readAll(), isEmpty);
    expect(await MemoryVault('alice', 'other', root: root).readAll(), isEmpty);
    final next = LocalJournal(vault());
    await next.restore();
    final loaded = next.memoriesOf(couple).single;
    expect(loaded.caption, item.caption);
    expect(loaded.photos, hasLength(2));
    expect(loaded.photos.first, isNotEmpty);
    await next.updateMemory(
      user: user,
      memoryId: item.id,
      expectedVersion: 1,
      caption: 'baru',
      photos: [],
    );
    expect((await vault().readAll()).single.caption, 'baru');
    final note = await next.addMemory(
      author: user,
      couple: couple,
      memoryDate: DateTime.now(),
      title: 'Catatan',
    );
    data.last ^= 1;
    await record.writeAsBytes(data);
    final check = vault();
    expect((await check.readAll()).single.id, note.id);
    expect(check.readFailed, isTrue);
    await next.deleteMemory(user: user, memoryId: note.id);
    await next.deleteMemory(user: user, memoryId: item.id);
    expect(await vault().readAll(), isEmpty);
  });
}
