import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Offset;

import '../media/memory_vault.dart';
import 'errors.dart';
import 'local_store.dart';
import 'models.dart';

/// Satu sesi untuk satu akun dan ruang.
/// Kenangan (blob foto terenkripsi) dikelola oleh [MemoryVault]; seluruh
/// entitas ringan (mood, surat, agenda, bucket list, coretan) dipersistensikan
/// ke Hive CE sebagai JSON per ruang agar bekerja offline-first.
class LocalJournal {
  LocalJournal(this.vault, {this.storeRoot});

  final MemoryVault vault;
  final Directory? storeRoot;

  Box<String>? _box;
  String get _boxName => LocalStore.roomBoxName(vault.user, vault.room);

  Future<void> _put(String key, Map<String, dynamic> data) async {
    final box = _box;
    if (box == null || !box.isOpen) return;
    await box.putJson(key, data);
  }

  Future<void> _delete(String key) async {
    final box = _box;
    if (box == null || !box.isOpen) return;
    await box.delete(key);
  }

  Future<void> restore() async {
    for (final item in await vault.readAll()) {
      _memories[item.id] = item;
    }
    _box = await LocalStore.openBox(_boxName, root: storeRoot);
    _moods.clear();
    _letters.clear();
    _events.clear();
    _bucket.clear();
    _doodles.clear();

    for (final entry in _box!.toMap().entries) {
      final key = entry.key;
      if (key is! String) continue;
      final map = LocalStore.decodeJson(entry.value);
      if (map == null) continue;
      try {
        if (key.startsWith('mood:')) {
          final moodKey = key.substring(5);
          _moods[moodKey] = _moodFromMap(map);
        } else if (key.startsWith('letter:')) {
          final coupleId = map['coupleId'] as String;
          _letters.putIfAbsent(coupleId, () => []).add(_letterFromMap(map));
        } else if (key.startsWith('event:')) {
          final event = _eventFromMap(map);
          _events[event.id] = event;
        } else if (key.startsWith('bucket:')) {
          final item = _bucketFromMap(map);
          _bucket[item.id] = item;
        } else if (key.startsWith('doodle:')) {
          final doodle = _doodleFromMap(map);
          _doodles[doodle.id] = doodle;
        }
      } catch (_) {
        // Satu entri rusak tidak boleh menggagalkan pemulihan data lainnya.
      }
    }
  }

  Future<void> close() async {
    await LocalStore.closeBox(_boxName);
    _box = null;
  }

  Future<void> purge() async {
    _moods.clear();
    _letters.clear();
    _events.clear();
    _bucket.clear();
    _doodles.clear();
    _box = null;
    await LocalStore.deleteBox(_boxName, root: storeRoot);
  }

  final Map<String, MoodEntry> _moods = {}; // key: couple|author|date
  final Map<String, List<Letter>> _letters = {}; // key: couple id
  final Map<String, Memory> _memories = {};
  final Map<String, CalendarEvent> _events = {};
  final Map<String, BucketItem> _bucket = {};
  final Map<String, Doodle> _doodles = {};

  int _seq = 0;
  String _nextId() => 'id-${++_seq}-${DateTime.now().microsecondsSinceEpoch}';

  /// FR-07: calendar-day counter, start day = day 0, same relationship timezone.
  int daysTogether(Couple couple) {
    final start = couple.relationshipStartDate;
    if (start == null) return 0;
    final now = DateTime.now();
    final startDay = DateTime(start.year, start.month, start.day);
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(startDay).inDays;
  }

  /// FR-08: moods of both members for today's local date.
  List<MoodEntry> todaysMoods(Couple couple) {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    return _moods.values.where((m) => m.localDate == todayDate).toList();
  }

  // ── F04: mood ──────────────────────────────────────────────────────────────

  /// BR-03: only the author may mutate; one mood per user per local date.
  Future<MoodEntry> upsertMood({
    required UserProfile author,
    required Couple couple,
    required MoodCode mood,
    String? note,
  }) async {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final key = '${couple.id}|${author.id}|${todayDate.toIso8601String()}';
    final existing = _moods[key];
    final entry = MoodEntry(
      id: existing?.id ?? _nextId(),
      authorId: author.id,
      authorName: author.displayName,
      moodCode: mood.name,
      localDate: todayDate,
      note: note,
      updatedAt: DateTime.now(),
    );
    _moods[key] = entry;
    await _put('mood:$key', _moodToMap(entry));
    return entry;
  }

  Future<void> deleteMood({
    required UserProfile author,
    required Couple couple,
  }) async {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final key = '${couple.id}|${author.id}|${todayDate.toIso8601String()}';
    _moods.remove(key);
    await _delete('mood:$key');
  }

  // ── F05: letters ───────────────────────────────────────────────────────────

  Future<Letter> sendLetter({
    required UserProfile sender,
    required Couple couple,
    required String body,
    String? operationUuid,
  }) async {
    if (body.trim().isEmpty) {
      throw ValidationException('EMPTY_BODY', 'Surat tidak boleh kosong.');
    }
    if (body.length > 5000) {
      throw ValidationException('TOO_LONG', 'Surat maksimal 5.000 karakter.');
    }
    final letter = Letter(
      id: operationUuid ?? _nextId(), // FR-10: client UUID dedup
      senderId: sender.id,
      senderName: sender.displayName,
      body: body.trim(),
      createdAt: DateTime.now(),
      status: LetterStatus.sent,
    );
    final list = _letters.putIfAbsent(couple.id, () => []);
    final duplicate = list.where((l) => l.id == letter.id).toList();
    if (duplicate.isNotEmpty) return duplicate.first; // idempotent retry
    list.add(letter);
    await _put('letter:${letter.id}', _letterToMap(couple.id, letter));
    return letter;
  }

  /// Returns letters of this couple, newest first, excluding deleted-by-sender.
  List<Letter> lettersOf(Couple couple) {
    final list = _letters[couple.id] ?? const <Letter>[];
    final sorted = [...list]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  Letter? letterById(String letterId) {
    for (final list in _letters.values) {
      for (final l in list) {
        if (l.id == letterId) return l;
      }
    }
    return null;
  }

  /// BR-03: only the sender may delete; letters are never edited.
  Future<void> deleteLetter({
    required UserProfile user,
    required String letterId,
  }) async {
    var removed = false;
    for (final list in _letters.values) {
      final before = list.length;
      list.removeWhere((l) => l.id == letterId && l.senderId == user.id);
      if (list.length != before) removed = true;
    }
    if (removed) {
      await _delete('letter:$letterId');
    }
  }

  void markRead(String letterId) {
    for (final entry in _letters.entries) {
      final list = entry.value;
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == letterId) {
          final updated = Letter(
            id: list[i].id,
            senderId: list[i].senderId,
            senderName: list[i].senderName,
            body: list[i].body,
            createdAt: list[i].createdAt,
            status: list[i].status,
            read: true,
            operationUuid: list[i].operationUuid,
          );
          list[i] = updated;
          unawaited(_put('letter:$letterId', _letterToMap(entry.key, updated)));
        }
      }
    }
  }

  // ── F08: memories ──────────────────────────────────────────────────────────

  List<Memory> memoriesOf(Couple couple) {
    final list = _memories.values.where((m) => m.coupleId == couple.id).toList()
      ..sort((a, b) => b.memoryDate.compareTo(a.memoryDate));
    return list;
  }

  Memory? memoryById(String id) => _memories[id];

  /// FR-26: 0–10 photos; a note-only memory must carry text or a title.
  Future<Memory> addMemory({
    required UserProfile author,
    required Couple couple,
    required DateTime memoryDate,
    String? title,
    String? caption,
    List<Uint8List> photos = const [],
    bool share = false,
    List<String> tags = const [],
  }) async {
    if (photos.length > 10) {
      throw ValidationException(
        'TOO_MANY_PHOTOS',
        'Maksimal 10 foto per kenangan.',
      );
    }
    final hasText =
        (title?.trim().isNotEmpty ?? false) ||
        (caption?.trim().isNotEmpty ?? false);
    if (photos.isEmpty && !hasText) {
      throw ValidationException(
        'EMPTY_MEMORY',
        'Kenangan tanpa foto perlu berisi catatan atau judul.',
      );
    }
    final memory = Memory(
      id: _nextId(),
      coupleId: couple.id,
      authorId: author.id,
      authorName: author.displayName,
      memoryDate: memoryDate,
      photos: photos,
      title: title?.trim(),
      caption: caption?.trim(),
      tags: tags,
    );
    await vault.write(memory, share: share);
    _memories[memory.id] = memory;
    return memory;
  }

  /// BR-03: only the author may edit or delete.
  Future<Memory> updateMemory({
    required UserProfile user,
    required String memoryId,
    required int expectedVersion,
    DateTime? memoryDate,
    String? title,
    String? caption,
    List<Uint8List>? photos,
    bool share = false,
    List<String>? tags,
  }) async {
    final current = _memories[memoryId];
    if (current == null) {
      throw NotFoundException('KENANGAN', 'Kenangan tidak ditemukan.');
    }
    if (current.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat mengubah kenangan.');
    }
    if (current.version != expectedVersion) {
      throw ConflictException(
        'Kenangan sudah berubah. Muat ulang lalu coba lagi.',
      );
    }
    final nextPhotos = photos ?? current.photos;
    if (nextPhotos.length > 10) {
      throw ValidationException(
        'TOO_MANY_PHOTOS',
        'Maksimal 10 foto per kenangan.',
      );
    }
    final updated = Memory(
      id: current.id,
      coupleId: current.coupleId,
      authorId: current.authorId,
      authorName: current.authorName,
      memoryDate: memoryDate ?? current.memoryDate,
      photos: nextPhotos,
      title: title ?? current.title,
      caption: caption ?? current.caption,
      tags: tags ?? current.tags,
      version: current.version + 1,
    );
    await vault.write(updated, share: share);
    _memories[memoryId] = updated;
    return updated;
  }

  Future<void> deleteMemory({
    required UserProfile user,
    required String memoryId,
  }) async {
    final current = _memories[memoryId];
    if (current == null) return;
    if (current.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat menghapus kenangan.');
    }
    await vault.remove(current.id);
    _memories.remove(memoryId);
  }

  // ── F09: calendar ──────────────────────────────────────────────────────────

  List<CalendarEvent> eventsOf(Couple couple) {
    final list = _events.values.where((e) => e.coupleId == couple.id).toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
    return list;
  }

  CalendarEvent? eventById(String id) => _events[id];

  /// FR-16: shared agenda CRUD; all-day uses a date, timed uses an instant.
  Future<CalendarEvent> upsertEvent({
    required UserProfile author,
    required Couple couple,
    required String title,
    required DateTime localDate,
    String? note,
    TimeOfDayValue? startTime,
    DateTime? reminderAt,
    String? eventId,
    int? expectedVersion,
  }) async {
    if (title.trim().isEmpty) {
      throw ValidationException('EMPTY_TITLE', 'Judul agenda wajib diisi.');
    }
    if (eventId != null) {
      final current = _events[eventId];
      if (current == null) {
        throw NotFoundException('AGENDA', 'Agenda tidak ditemukan.');
      }
      if (expectedVersion != null && current.version != expectedVersion) {
        throw ConflictException(
          'Agenda sudah berubah. Muat ulang lalu coba lagi.',
        );
      }
      final updated = CalendarEvent(
        id: current.id,
        coupleId: current.coupleId,
        authorId: current.authorId,
        title: title.trim(),
        localDate: localDate,
        note: note?.trim(),
        startTime: startTime,
        allDay: startTime == null,
        reminderAt: reminderAt,
        version: current.version + 1,
      );
      _events[eventId] = updated;
      await _put('event:${updated.id}', _eventToMap(updated));
      return updated;
    }
    final event = CalendarEvent(
      id: _nextId(),
      coupleId: couple.id,
      authorId: author.id,
      title: title.trim(),
      localDate: localDate,
      note: note?.trim(),
      startTime: startTime,
      allDay: startTime == null,
      reminderAt: reminderAt,
    );
    _events[event.id] = event;
    await _put('event:${event.id}', _eventToMap(event));
    return event;
  }

  Future<void> deleteEvent({required String eventId}) async {
    _events.remove(eventId);
    await _delete('event:$eventId');
  }

  // ── F10: bucket list ───────────────────────────────────────────────────────

  List<BucketItem> bucketItemsOf(Couple couple) =>
      _bucket.values.where((b) => b.coupleId == couple.id).toList();

  BucketItem? bucketById(String id) => _bucket[id];

  /// FR-17: both members may add, complete, edit and delete.
  Future<BucketItem> addBucketItem({
    required UserProfile author,
    required Couple couple,
    required String title,
  }) async {
    if (title.trim().isEmpty) {
      throw ValidationException('EMPTY_TITLE', 'Judul impian wajib diisi.');
    }
    final item = BucketItem(
      id: _nextId(),
      coupleId: couple.id,
      authorId: author.id,
      title: title.trim(),
    );
    _bucket[item.id] = item;
    await _put('bucket:${item.id}', _bucketToMap(item));
    return item;
  }

  Future<BucketItem> updateBucketItem({
    required String itemId,
    required int expectedVersion,
    String? title,
    bool? completed,
    String? completedBy,
  }) async {
    final current = _bucket[itemId];
    if (current == null) {
      throw NotFoundException('IMPIAN', 'Impian tidak ditemukan.');
    }
    if (current.version != expectedVersion) {
      throw ConflictException(
        'Impian sudah berubah. Muat ulang lalu coba lagi.',
      );
    }
    final updated = BucketItem(
      id: current.id,
      coupleId: current.coupleId,
      authorId: current.authorId,
      title: (title ?? current.title).trim(),
      completedAt: completed == null
          ? current.completedAt
          : (completed ? DateTime.now() : null),
      completedBy: completed == null
          ? current.completedBy
          : (completed ? completedBy : null),
      version: current.version + 1,
    );
    _bucket[itemId] = updated;
    await _put('bucket:${updated.id}', _bucketToMap(updated));
    return updated;
  }

  Future<void> deleteBucketItem({required String itemId}) async {
    _bucket.remove(itemId);
    await _delete('bucket:$itemId');
  }

  // ── F11: doodles ───────────────────────────────────────────────────────────

  /// FR-27: private doodles are visible only to their author; the partner
  /// never sees them in a list, detail, push or widget.
  List<Doodle> doodlesOf(Couple couple, String userId, {DoodleFilter? filter}) {
    final all =
        _doodles.values
            .where(
              (d) =>
                  d.coupleId == couple.id &&
                  (d.mode == DoodleMode.shared || d.authorId == userId),
            )
            .where(
              (d) => switch (filter) {
                DoodleFilter.sent =>
                  d.mode == DoodleMode.shared && d.authorId == userId,
                DoodleFilter.personal => d.authorId == userId,
                _ => true,
              },
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  Doodle? doodleById(String id) => _doodles[id];

  Future<Doodle> saveDoodle({
    required UserProfile author,
    required Couple couple,
    required List<List<Offset>> lines,
    required DoodleMode mode,
  }) async {
    if (lines.isEmpty) {
      throw ValidationException('EMPTY_CANVAS', 'Kanvas masih kosong.');
    }
    final doodle = Doodle(
      id: _nextId(),
      coupleId: couple.id,
      authorId: author.id,
      authorName: author.displayName,
      mode: mode,
      lines: lines,
      createdAt: DateTime.now(),
    );
    _doodles[doodle.id] = doodle;
    await _put('doodle:${doodle.id}', _doodleToMap(doodle));
    return doodle;
  }

  Future<void> deleteDoodle({
    required UserProfile user,
    required String doodleId,
  }) async {
    final doodle = _doodles[doodleId];
    if (doodle == null) return;
    if (doodle.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat menghapus coretan.');
    }
    _doodles.remove(doodleId);
    await _delete('doodle:$doodleId');
  }

  // ── JSON serialization (zero codegen) ──────────────────────────────────────

  static Map<String, dynamic> _moodToMap(MoodEntry m) => {
    'id': m.id,
    'authorId': m.authorId,
    'authorName': m.authorName,
    'moodCode': m.moodCode,
    'localDate': m.localDate.toIso8601String(),
    'note': m.note,
    'updatedAt': m.updatedAt?.toIso8601String(),
  };

  static MoodEntry _moodFromMap(Map<String, dynamic> m) => MoodEntry(
    id: m['id'] as String,
    authorId: m['authorId'] as String,
    authorName: m['authorName'] as String,
    moodCode: m['moodCode'] as String,
    localDate: DateTime.parse(m['localDate'] as String),
    note: m['note'] as String?,
    updatedAt: m['updatedAt'] is String
        ? DateTime.tryParse(m['updatedAt'] as String)
        : null,
  );

  static Map<String, dynamic> _letterToMap(String coupleId, Letter l) => {
    'coupleId': coupleId,
    'id': l.id,
    'senderId': l.senderId,
    'senderName': l.senderName,
    'body': l.body,
    'createdAt': l.createdAt.toIso8601String(),
    'status': l.status.name,
    'read': l.read,
    'operationUuid': l.operationUuid,
  };

  static Letter _letterFromMap(Map<String, dynamic> m) => Letter(
    id: m['id'] as String,
    senderId: m['senderId'] as String,
    senderName: m['senderName'] as String,
    body: m['body'] as String,
    createdAt: DateTime.parse(m['createdAt'] as String),
    status: LetterStatus.values.firstWhere(
      (s) => s.name == m['status'],
      orElse: () => LetterStatus.sent,
    ),
    read: m['read'] as bool? ?? false,
    operationUuid: m['operationUuid'] as String?,
  );

  static Map<String, dynamic> _eventToMap(CalendarEvent e) => {
    'id': e.id,
    'coupleId': e.coupleId,
    'authorId': e.authorId,
    'title': e.title,
    'localDate': e.localDate.toIso8601String(),
    'note': e.note,
    'startHour': e.startTime?.hour,
    'startMinute': e.startTime?.minute,
    'allDay': e.allDay,
    'reminderAt': e.reminderAt?.toIso8601String(),
    'version': e.version,
  };

  static CalendarEvent _eventFromMap(Map<String, dynamic> m) => CalendarEvent(
    id: m['id'] as String,
    coupleId: m['coupleId'] as String,
    authorId: m['authorId'] as String,
    title: m['title'] as String,
    localDate: DateTime.parse(m['localDate'] as String),
    note: m['note'] as String?,
    startTime: m['startHour'] is int && m['startMinute'] is int
        ? TimeOfDayValue(m['startHour'] as int, m['startMinute'] as int)
        : null,
    allDay: m['allDay'] as bool? ?? true,
    reminderAt: m['reminderAt'] is String
        ? DateTime.tryParse(m['reminderAt'] as String)
        : null,
    version: m['version'] as int? ?? 1,
  );

  static Map<String, dynamic> _bucketToMap(BucketItem b) => {
    'id': b.id,
    'coupleId': b.coupleId,
    'authorId': b.authorId,
    'title': b.title,
    'completedAt': b.completedAt?.toIso8601String(),
    'completedBy': b.completedBy,
    'version': b.version,
  };

  static BucketItem _bucketFromMap(Map<String, dynamic> m) => BucketItem(
    id: m['id'] as String,
    coupleId: m['coupleId'] as String,
    authorId: m['authorId'] as String,
    title: m['title'] as String,
    completedAt: m['completedAt'] is String
        ? DateTime.tryParse(m['completedAt'] as String)
        : null,
    completedBy: m['completedBy'] as String?,
    version: m['version'] as int? ?? 1,
  );

  static Map<String, dynamic> _doodleToMap(Doodle d) => {
    'id': d.id,
    'coupleId': d.coupleId,
    'authorId': d.authorId,
    'authorName': d.authorName,
    'mode': d.mode.name,
    'lines': [
      for (final stroke in d.lines)
        [
          for (final p in stroke) [p.dx, p.dy],
        ],
    ],
    'createdAt': d.createdAt.toIso8601String(),
  };

  static Doodle _doodleFromMap(Map<String, dynamic> m) => Doodle(
    id: m['id'] as String,
    coupleId: m['coupleId'] as String,
    authorId: m['authorId'] as String,
    authorName: m['authorName'] as String,
    mode: DoodleMode.values.firstWhere(
      (mode) => mode.name == m['mode'],
      orElse: () => DoodleMode.shared,
    ),
    lines: [
      for (final stroke in (m['lines'] as List))
        [
          for (final p in (stroke as List))
            Offset(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
    ],
    createdAt: DateTime.parse(m['createdAt'] as String),
  );
}
