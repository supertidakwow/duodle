import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Offset;

import 'errors.dart';
import 'models.dart';
import '../media/memory_vault.dart';

/// Satu sesi untuk satu akun dan ruang. Hanya kenangan yang persisten.
class LocalJournal {
  LocalJournal(this.vault);
  final MemoryVault vault;
  Future<void> restore() async {
    for (final item in await vault.readAll()) {
      _memories[item.id] = item;
    }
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

    return entry;
  }

  Future<void> deleteMood({
    required UserProfile author,
    required Couple couple,
  }) async {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    _moods.remove('${couple.id}|${author.id}|${todayDate.toIso8601String()}');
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
    for (final list in _letters.values) {
      list.removeWhere((l) => l.id == letterId && l.senderId == user.id);
    }
  }

  void markRead(String letterId) {
    for (final list in _letters.values) {
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == letterId) {
          list[i] = Letter(
            id: list[i].id,
            senderId: list[i].senderId,
            senderName: list[i].senderName,
            body: list[i].body,
            createdAt: list[i].createdAt,
            status: list[i].status,
            read: true,
            operationUuid: list[i].operationUuid,
          );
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
    return event;
  }

  Future<void> deleteEvent({required String eventId}) async {
    _events.remove(eventId);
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
    return updated;
  }

  Future<void> deleteBucketItem({required String itemId}) async {
    _bucket.remove(itemId);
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
  }
}
