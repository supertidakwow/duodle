import 'package:krippgc_flutter/krippgc_flutter.dart' show BridgeError;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:duodle/core/media/room_keys.dart';
import 'package:duodle/core/data/errors.dart';

import 'package:duodle/core/data/local_journal.dart';
import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/media/memory_vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Pemulihan HP baru hanya menerima kode dan public key yang sesuai',
    () async {
      // ignore: invalid_use_of_visible_for_testing_member
      FlutterSecureStorage.setMockInitialValues({});
      final root = await Directory.systemTemp.createTemp('recovery-test-');
      addTearDown(() => root.delete(recursive: true));
      final first = MemoryVault('alice', 'room', root: root);
      final key = await first.ensurePublicKey();
      final fingerprint = await RoomKeys.fingerprint(key);
      expect(fingerprint, hasLength(64));
      expect(base64Encode(key), hasLength(1628));
      await first.write(
        Memory(
          id: 'test',
          coupleId: 'room',
          authorId: 'alice',
          authorName: 'Alice',
          memoryDate: DateTime(2025),
          photos: [],
          title: 'rahasia',
        ),
      );
      final backup = await first.exportRecovery();
      expect(base64Encode(backup.encryptedBackup), hasLength(124));
      // Simulasi HP baru dengan salinan file .memory dan tanpa kunci perangkat.
      // ignore: invalid_use_of_visible_for_testing_member
      FlutterSecureStorage.setMockInitialValues({});
      final empty = await root.createTemp('empty-');
      final fresh = MemoryVault(
        'alice',
        'room',
        root: empty,
        lookupPublicKey: () async => key,
      );
      await expectLater(
        fresh.ensurePublicKey(),
        throwsA(isA<ValidationException>()),
      );
      final next = MemoryVault('alice', 'room', root: root);
      expect(await next.readAll(), isEmpty);
      final wrong = Uint8List.fromList(backup.recoveryKey);
      wrong.last ^= 1;
      await expectLater(
        next.restoreRecovery(backup.encryptedBackup, wrong, key),
        throwsA(BridgeError.authentication),
      );
      await expectLater(
        next.restoreRecovery(
          backup.encryptedBackup,
          backup.recoveryKey,
          Uint8List(key.length),
        ),
        throwsStateError,
      );
      expect(await next.localPublicKey(), isNull);
      await next.restoreRecovery(
        backup.encryptedBackup,
        backup.recoveryKey,
        key,
      );
      expect(
        await RoomKeys.fingerprint((await next.localPublicKey())!),
        fingerprint,
      );
      expect((await next.readAll()).single.title, 'rahasia');
      await expectLater(
        next.restoreRecovery(backup.encryptedBackup, backup.recoveryKey, key),
        throwsStateError,
      );
    },
  );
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
    var lookups = 0;
    MemoryVault vault() => MemoryVault(
      'alice',
      'room',
      root: root,
      lookupPublicKey: () async {
        if (++lookups > 1) throw const SocketException('offline');
        return null;
      },
    );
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
    expect(lookups, 1);
  });
}
