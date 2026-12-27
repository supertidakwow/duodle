import 'dart:io';

import 'package:duodle/core/data/local_journal.dart';
import 'package:duodle/core/data/local_store.dart';
import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/media/memory_vault.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late Directory vaultDir;
  late Directory hiveDir;

  const user = UserProfile(
    id: 'user-1',
    displayName: 'Ayu',
    email: 'ayu@duodle.test',
  );
  const partner = UserProfile(
    id: 'user-2',
    displayName: 'Raka',
    email: 'raka@duodle.test',
  );
  const couple = Couple(
    id: 'room-1',
    state: CoupleState.active,
    partnerId: 'user-2',
    partnerName: 'Raka',
  );

  LocalJournal makeJournal({String userId = 'user-1', String roomId = 'room-1'}) =>
      LocalJournal(
        MemoryVault(userId, roomId, root: vaultDir),
        storeRoot: hiveDir,
      );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('duodle-hive-test-');
    vaultDir = Directory('${tempDir.path}${Platform.pathSeparator}vault');
    hiveDir = Directory('${tempDir.path}${Platform.pathSeparator}hive');
    await vaultDir.create(recursive: true);
    await hiveDir.create(recursive: true);
  });

  tearDown(() async {
    await LocalStore.closeAll();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('box names isolate different users and rooms', () {
    expect(
      LocalStore.roomBoxName('u1', 'r1'),
      isNot(LocalStore.roomBoxName('u1', 'r2')),
    );
    expect(
      LocalStore.roomBoxName('u1', 'r1'),
      isNot(LocalStore.roomBoxName('u2', 'r1')),
    );
    expect(
      LocalStore.accountBoxName('u1'),
      isNot(LocalStore.accountBoxName('u2')),
    );
  });

  test('round-trips moods, letters, events, bucket items, and doodles', () async {
    final first = makeJournal();
    await first.restore();

    await first.upsertMood(
      author: user,
      couple: couple,
      mood: MoodCode.happy,
      note: 'Hari yang hangat',
    );
    await first.upsertMood(
      author: partner,
      couple: couple,
      mood: MoodCode.calm,
    );

    final letter = await first.sendLetter(
      sender: user,
      couple: couple,
      body: 'Halo dari kemarin!',
      operationUuid: 'letter-uuid-1',
    );
    first.markRead(letter.id);
    // Allow unawaited markRead persistence to flush before closing.
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final allDayEvent = await first.upsertEvent(
      author: user,
      couple: couple,
      title: 'Anniversary',
      localDate: DateTime(2026, 12, 30),
    );
    final reminder = DateTime(2026, 12, 31, 18, 0);
    final timedEvent = await first.upsertEvent(
      author: user,
      couple: couple,
      title: 'Makan malam',
      localDate: DateTime(2026, 12, 31),
      note: 'Tempat favorit',
      startTime: const TimeOfDayValue(19, 30),
      reminderAt: reminder,
    );
    await first.upsertEvent(
      author: user,
      couple: couple,
      title: 'Makan malam spesial',
      localDate: DateTime(2026, 12, 31),
      note: 'Sudah reservasi',
      startTime: const TimeOfDayValue(20, 0),
      reminderAt: reminder,
      eventId: timedEvent.id,
      expectedVersion: timedEvent.version,
    );

    final bucket1 = await first.addBucketItem(
      author: user,
      couple: couple,
      title: 'Lihat matahari terbit',
    );
    await first.updateBucketItem(
      itemId: bucket1.id,
      expectedVersion: bucket1.version,
      completed: true,
      completedBy: partner.id,
    );

    final sharedDoodle = await first.saveDoodle(
      author: user,
      couple: couple,
      lines: const [
        [Offset(0.1, 0.2), Offset(0.5, 0.8)],
      ],
      mode: DoodleMode.shared,
    );
    final privateDoodle = await first.saveDoodle(
      author: user,
      couple: couple,
      lines: const [
        [Offset(0.3, 0.3)],
      ],
      mode: DoodleMode.private,
    );

    await first.close();

    // Reopen fresh instance from the same Hive directory.
    final second = makeJournal();
    await second.restore();

    final moods = second.todaysMoods(couple);
    expect(moods.length, 2);
    expect(
      moods.firstWhere((m) => m.authorId == user.id).note,
      'Hari yang hangat',
    );

    final letters = second.lettersOf(couple);
    expect(letters.length, 1);
    expect(letters.first.body, 'Halo dari kemarin!');
    expect(letters.first.read, isTrue);

    final events = second.eventsOf(couple);
    expect(events.length, 2);
    final restoredTimed = second.eventById(timedEvent.id)!;
    expect(restoredTimed.title, 'Makan malam spesial');
    expect(restoredTimed.startTime?.hour, 20);
    expect(restoredTimed.startTime?.minute, 0);
    expect(restoredTimed.allDay, isFalse);
    expect(restoredTimed.version, 2);
    expect(second.eventById(allDayEvent.id)!.allDay, isTrue);

    final bucketItems = second.bucketItemsOf(couple);
    expect(bucketItems.length, 1);
    expect(bucketItems.first.done, isTrue);
    expect(bucketItems.first.completedBy, partner.id);

    expect(second.doodlesOf(couple, user.id).length, 2);
    expect(second.doodlesOf(couple, partner.id).map((d) => d.id), [
      sharedDoodle.id,
    ]);
    expect(second.doodleById(privateDoodle.id)!.lines.first.first.dx, 0.3);

    // Verify deletes also persist across restarts.
    await second.deleteMood(author: partner, couple: couple);
    await second.deleteLetter(user: user, letterId: letter.id);
    await second.deleteEvent(eventId: allDayEvent.id);
    await second.deleteBucketItem(itemId: bucket1.id);
    await second.deleteDoodle(user: user, doodleId: sharedDoodle.id);
    await second.close();

    final third = makeJournal();
    await third.restore();
    expect(third.todaysMoods(couple).length, 1);
    expect(third.lettersOf(couple), isEmpty);
    expect(third.eventsOf(couple).length, 1);
    expect(third.bucketItemsOf(couple), isEmpty);
    expect(third.doodlesOf(couple, user.id).map((d) => d.id), [
      privateDoodle.id,
    ]);
  });

  test('purge deletes Hive box from disk', () async {
    final first = makeJournal();
    await first.restore();
    await first.addBucketItem(
      author: user,
      couple: couple,
      title: 'Akan dihapus',
    );
    await first.purge();

    final second = makeJournal();
    await second.restore();
    expect(second.bucketItemsOf(couple), isEmpty);
  });

  test('skips corrupt JSON entries without failing restore', () async {
    final boxName = LocalStore.roomBoxName(user.id, couple.id);
    final box = await LocalStore.openBox(boxName, root: hiveDir);
    await box.put('mood:bad', '{not-valid-json');
    await box.put('bucket:bad-schema', '{"id": 123}');
    await LocalStore.closeBox(boxName);

    final journal = makeJournal();
    await journal.restore();
    await journal.addBucketItem(
      author: user,
      couple: couple,
      title: 'Valid item',
    );
    await journal.close();

    final reopened = makeJournal();
    await reopened.restore();
    expect(reopened.bucketItemsOf(couple).map((b) => b.title), ['Valid item']);
  });
}
