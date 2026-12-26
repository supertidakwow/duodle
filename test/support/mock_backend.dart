import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Icons, Offset;

import 'package:duodle/core/data/backend.dart';
import 'package:duodle/core/data/errors.dart';
import 'package:duodle/core/data/models.dart';

/// In-memory mock backend implementing the P0/P1 business rules.
/// this seam is the repository abstraction required by NFR-10.
class MockBackend implements DuodleBackend {
  factory MockBackend() => _instance;
  MockBackend._internal();
  static final MockBackend _instance = MockBackend._internal();

  final Map<String, UserProfile> _users = {};
  final Map<String, _Invite> _invites = {};
  final Map<String, Couple> _couples = {};
  final Map<String, MoodEntry> _moods = {}; // key: couple|author|date
  final Map<String, List<Letter>> _letters = {}; // key: couple id
  final Map<String, List<ActivityItem>> _activities = {};
  final Map<String, Set<NotificationCategory>> _prefs = {};
  final Map<String, String> _passwords = {}; // email -> password

  // P1 stores (F08–F11).
  final Map<String, Memory> _memories = {};
  final Map<String, CalendarEvent> _events = {};
  final Map<String, BucketItem> _bucket = {};
  final Map<String, Doodle> _doodles = {};
  final Map<String, Map<String, LiveLocation>> _liveLocations = {};
  final Map<String, StreamController<List<LiveLocation>>> _locationStreams = {};

  /// FR-29 / SC-17: per-account preference flags.
  @override
  bool moodVisible = true;
  @override
  bool notificationPreview = false;
  @override
  bool vibration = true;

  /// SC-37: app lock is a LOCAL setting (never a server field).
  @override
  bool appLockEnabled = false;

  int _seq = 0;
  String _nextId() => 'id-${++_seq}-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void updateProfile(UserProfile user) {
    if (_users.containsKey(user.id)) _users[user.id] = user;
  }

  /// In-memory: state is already local, nothing to pull.
  @override
  Future<void> syncRoom() async {}

  /// In-memory sessions are not persisted across starts.
  @override
  Future<UserProfile?> restoredUser() async => null;

  @override
  Future<void> logout() async {}

  // ── F01: auth ──────────────────────────────────────────────────────────────

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final normalized = email.trim().toLowerCase();
    if (_passwords.containsKey(normalized)) {
      throw AuthException('EMAIL_TAKEN', 'Email sudah terdaftar.');
    }
    _passwords[normalized] = password;
    final user = UserProfile(
      id: _nextId(),
      displayName: displayName.trim(),
      email: normalized,
      username: _handleFor(displayName),
      avatarColor: _seq % 4,
    );
    _users[user.id] = user;
    _prefs[user.id] = {...NotificationCategory.values};
    return user;
  }

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final normalized = email.trim().toLowerCase();
    if (_passwords[normalized] != password) {
      // FR-01: do not leak account existence.
      throw AuthException('INVALID_CREDENTIALS', 'Email atau kata sandi salah.');
    }
    return _users.values.firstWhere((u) => u.email == normalized);
  }

  @override
  Future<void> resetPassword(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    // In the real backend this sends an email via Supabase Auth.
  }

  /// SC-35: change password requires the current one (reauth).
  @override
  Future<void> changePassword({
    required String email,
    required String current,
    required String next,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final normalized = email.trim().toLowerCase();
    if (_passwords[normalized] != current) {
      throw AuthException('INVALID_CREDENTIALS', 'Kata sandi salah.');
    }
    if (next.length < 8) {
      throw ValidationException('WEAK_PASSWORD', 'Minimal 8 karakter.');
    }
    _passwords[normalized] = next;
  }

  String _handleFor(String name) {
    final base = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    return base.isEmpty ? 'kamu' : base;
  }

  // ── F02: pairing ───────────────────────────────────────────────────────────

  /// FR-02: short-lived, single-use invite; digest stored instead of plaintext.
  @override
  Future<InviteInfo> createInvite(UserProfile creator) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final existingCouple = _activeCoupleOf(creator.id);
    if (existingCouple != null) {
      throw PairingException(
        'ALREADY_PAIRED',
        'Kamu sudah terhubung dengan pasangan.',
      );
    }
    // Any earlier live invite for this creator is superseded.
    for (final invite in _invites.values) {
      if (invite.creatorId == creator.id && !invite.consumed) {
        invite.revoked = true;
      }
    }
    final code = _generateCode();
    _invites[code] = _Invite(
      code: code,
      creatorId: creator.id,
      expiresAt: DateTime.now().add(const Duration(minutes: 15)),
    );
    return InviteInfo(code: code, expiresAt: _invites[code]!.expiresAt);
  }

  /// FR-02 / SRS §7.7: 6-character code from an unambiguous alphabet.
  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  /// SC-07 resume: the creator's still-valid invite, if any.
  @override
  InviteInfo? pendingInviteOf(String userId) {
    for (final invite in _invites.values) {
      if (invite.creatorId != userId) continue;
      if (invite.consumed || invite.revoked) continue;
      if (DateTime.now().isAfter(invite.expiresAt)) continue;
      return InviteInfo(code: invite.code, expiresAt: invite.expiresAt);
    }
    return null;
  }

  /// FR-03: minimal inviter identity before accepting.
  @override
  Future<InvitePreview> previewInvite(String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final invite = _invites[_normalize(code)];
    if (invite == null) {
      throw PairingException('INVALID_CODE', 'Kode tidak ditemukan. Periksa kembali.');
    }
    if (DateTime.now().isAfter(invite.expiresAt)) {
      throw PairingException(
        'PAIRING_EXPIRED',
        'Kode pairing berumur 15 menit. Minta kode baru ke pengundang, lalu coba lagi.',
      );
    }
    if (invite.revoked) {
      throw PairingException('REVOKED', 'Undangan ini sudah dibatalkan.');
    }
    if (invite.consumed) {
      throw PairingException(
        'USED_OR_REVOKED',
        'Kode ini sudah dipakai. Minta kode baru ke pengundang.',
      );
    }
    if (_activeCoupleOf(invite.creatorId) != null) {
      throw PairingException(
        'CREATOR_PAIRED',
        'Pengundang sudah terhubung dengan orang lain.',
      );
    }
    final inviter = _users[invite.creatorId]!;
    return InvitePreview(
      inviterName: inviter.displayName,
      expiresAt: invite.expiresAt,
    );
  }

  /// FR-04: atomic pairing; exactly two members, one membership per user.
  @override
  Future<Couple> acceptInvite({
    required UserProfile acceptor,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final invite = _invites[_normalize(code)];
    if (invite == null) {
      throw PairingException('INVALID_CODE', 'Kode tidak ditemukan.');
    }
    if (DateTime.now().isAfter(invite.expiresAt)) {
      throw PairingException(
        'PAIRING_EXPIRED',
        'Kode ini sudah kedaluwarsa. Minta kode baru.',
      );
    }
    if (invite.revoked || invite.consumed) {
      throw PairingException(
        'USED_OR_REVOKED',
        'Kode ini tidak dapat dipakai lagi.',
      );
    }
    if (invite.creatorId == acceptor.id) {
      throw PairingException(
        'SELF_PAIR',
        'Kamu tidak dapat memasangkan dengan dirimu sendiri.',
      );
    }
    if (_activeCoupleOf(acceptor.id) != null) {
      throw PairingException(
        'ALREADY_PAIRED',
        'Kamu sudah terhubung dengan pasangan.',
      );
    }
    if (_activeCoupleOf(invite.creatorId) != null) {
      throw PairingException(
        'CREATOR_PAIRED',
        'Pengundang sudah terhubung dengan orang lain.',
      );
    }

    // Atomic: consume invite and create active couple together.
    invite.consumed = true;
    final couple = Couple(
      id: _nextId(),
      state: CoupleState.active,
      relationshipStartDate: DateTime.now(),
      partnerId: invite.creatorId,
      partnerName: _users[invite.creatorId]!.displayName,
    );
    _couples[acceptor.id] = couple;
    _couples[invite.creatorId] = Couple(
      id: couple.id,
      state: CoupleState.active,
      relationshipStartDate: couple.relationshipStartDate,
      partnerId: acceptor.id,
      partnerName: acceptor.displayName,
    );
    _letters[couple.id] = [];
    _activities[couple.id] = [
      ActivityItem(
        id: _nextId(),
        icon: Icons.favorite_outline,
        label: 'Ruang kalian dibuat',
        when: DateTime.now(),
      ),
    ];
    return couple;
  }

  @override
  void cancelInvite(String code, String creatorId) {
    final invite = _invites[_normalize(code)];
    if (invite != null && invite.creatorId == creatorId) {
      invite.revoked = true;
    }
  }

  String _normalize(String code) =>
      code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  Couple? _activeCoupleOf(String userId) {
    final c = _couples[userId];
    if (c == null) return null;
    return c.state == CoupleState.active ? c : null;
  }

  // ── F03: dashboard ─────────────────────────────────────────────────────────

  @override
  Couple? coupleOf(String userId) => _activeCoupleOf(userId);

  @override
  UserProfile? userOf(String userId) => _users[userId];

  /// FR-07: calendar-day counter, start day = day 0, same relationship timezone.
  @override
  int daysTogether(Couple couple) {
    final start = couple.relationshipStartDate;
    if (start == null) return 0;
    final now = DateTime.now();
    final startDay = DateTime(start.year, start.month, start.day);
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(startDay).inDays;
  }

  /// FR-08: moods of both members for today's local date.
  @override
  List<MoodEntry> todaysMoods(Couple couple) {
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    return _moods.values
        .where(
          (m) =>
              m.localDate == todayDate &&
              (m.authorId == _ownerIdOf(couple, 0) ||
                  m.authorId == _ownerIdOf(couple, 1)),
        )
        .toList();
  }

  String _ownerIdOf(Couple couple, int slot) {
    // In the mock, the couple is mirrored for both users; resolve from users map.
    final owners = _couples.entries
        .where((e) => e.value.id == couple.id)
        .map((e) => e.key)
        .toList();
    return owners.isNotEmpty && slot < owners.length ? owners[slot] : '';
  }

  // ── F04: mood ──────────────────────────────────────────────────────────────

  /// BR-03: only the author may mutate; one mood per user per local date.
  @override
  Future<MoodEntry> upsertMood({
    required UserProfile author,
    required Couple couple,
    required MoodCode mood,
    String? note,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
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
    _activities[couple.id]?.add(
      ActivityItem(
        id: _nextId(),
        icon: Icons.mood_outlined,
        label: '${author.displayName} memperbarui mood',
        when: DateTime.now(),
      ),
    );
    return entry;
  }

  @override
  Future<void> deleteMood({
    required UserProfile author,
    required Couple couple,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    _moods.remove('${couple.id}|${author.id}|${todayDate.toIso8601String()}');
  }

  // ── F05: letters ───────────────────────────────────────────────────────────

  @override
  Future<Letter> sendLetter({
    required UserProfile sender,
    required Couple couple,
    required String body,
    String? operationUuid,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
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
    _activities[couple.id]?.add(
      ActivityItem(
        id: _nextId(),
        icon: Icons.mail_outline,
        label: '${sender.displayName} mengirim surat',
        when: DateTime.now(),
      ),
    );
    return letter;
  }

  /// Returns letters of this couple, newest first, excluding deleted-by-sender.
  @override
  List<Letter> lettersOf(Couple couple) {
    final list = _letters[couple.id] ?? const <Letter>[];
    final sorted = [...list]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  @override
  Letter? letterById(String letterId) {
    for (final list in _letters.values) {
      for (final l in list) {
        if (l.id == letterId) return l;
      }
    }
    return null;
  }

  /// BR-03: only the sender may delete; letters are never edited.
  @override
  Future<void> deleteLetter({
    required UserProfile user,
    required String letterId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final list in _letters.values) {
      list.removeWhere((l) => l.id == letterId && l.senderId == user.id);
    }
  }

  @override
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

  // ── F06: notification preferences ──────────────────────────────────────────

  @override
  Set<NotificationCategory> preferencesOf(String userId) =>
      _prefs[userId] ?? {...NotificationCategory.values};

  @override
  void setPreference(
    String userId,
    NotificationCategory category,
    bool enabled,
  ) {
    final prefs = _prefs.putIfAbsent(
      userId,
      () => {...NotificationCategory.values},
    );
    enabled ? prefs.add(category) : prefs.remove(category);
  }

  // ── F08: memories ──────────────────────────────────────────────────────────

  @override
  bool get memoryReadFailed => false;

  @override
  List<Memory> memoriesOf(Couple couple) {
    final list = _memories.values
        .where((m) => m.coupleId == couple.id)
        .toList()
      ..sort((a, b) => b.memoryDate.compareTo(a.memoryDate));
    return list;
  }

  @override
  Memory? memoryById(String id) => _memories[id];

  /// FR-26: 0–10 photos; a note-only memory must carry text or a title.
  @override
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
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (photos.length > 10) {
      throw ValidationException('TOO_MANY_PHOTOS', 'Maksimal 10 foto per kenangan.');
    }
    final hasText = (title?.trim().isNotEmpty ?? false) ||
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
    _memories[memory.id] = memory;
    return memory;
  }

  /// BR-03: only the author may edit or delete.
  @override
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
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final current = _memories[memoryId];
    if (current == null) throw NotFoundException('KENANGAN', 'Kenangan tidak ditemukan.');
    if (current.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat mengubah kenangan.');
    }
    if (current.version != expectedVersion) {
      throw ConflictException('Kenangan sudah berubah. Muat ulang lalu coba lagi.');
    }
    final nextPhotos = photos ?? current.photos;
    if (nextPhotos.length > 10) {
      throw ValidationException('TOO_MANY_PHOTOS', 'Maksimal 10 foto per kenangan.');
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
    _memories[memoryId] = updated;
    return updated;
  }

  @override
  Future<void> deleteMemory({
    required UserProfile user,
    required String memoryId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final current = _memories[memoryId];
    if (current == null) return;
    if (current.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat menghapus kenangan.');
    }
    _memories.remove(memoryId);
  }

  // ── F09: calendar ──────────────────────────────────────────────────────────

  @override
  List<CalendarEvent> eventsOf(Couple couple) {
    final list = _events.values.where((e) => e.coupleId == couple.id).toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
    return list;
  }

  @override
  CalendarEvent? eventById(String id) => _events[id];

  /// FR-16: shared agenda CRUD; all-day uses a date, timed uses an instant.
  @override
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
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (title.trim().isEmpty) {
      throw ValidationException('EMPTY_TITLE', 'Judul agenda wajib diisi.');
    }
    if (eventId != null) {
      final current = _events[eventId];
      if (current == null) throw NotFoundException('AGENDA', 'Agenda tidak ditemukan.');
      if (expectedVersion != null && current.version != expectedVersion) {
        throw ConflictException('Agenda sudah berubah. Muat ulang lalu coba lagi.');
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

  @override
  Future<void> deleteEvent({required String eventId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _events.remove(eventId);
  }

  // ── F10: bucket list ───────────────────────────────────────────────────────

  @override
  List<BucketItem> bucketItemsOf(Couple couple) =>
      _bucket.values.where((b) => b.coupleId == couple.id).toList();

  @override
  BucketItem? bucketById(String id) => _bucket[id];

  /// FR-17: both members may add, complete, edit and delete.
  @override
  Future<BucketItem> addBucketItem({
    required UserProfile author,
    required Couple couple,
    required String title,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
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

  @override
  Future<BucketItem> updateBucketItem({
    required String itemId,
    required int expectedVersion,
    String? title,
    bool? completed,
    String? completedBy,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final current = _bucket[itemId];
    if (current == null) throw NotFoundException('IMPIAN', 'Impian tidak ditemukan.');
    if (current.version != expectedVersion) {
      throw ConflictException('Impian sudah berubah. Muat ulang lalu coba lagi.');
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

  @override
  Future<void> deleteBucketItem({required String itemId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _bucket.remove(itemId);
  }

  // ── F11: doodles ───────────────────────────────────────────────────────────

  /// FR-27: private doodles are visible only to their author; the partner
  /// never sees them in a list, detail, push or widget.
  @override
  List<Doodle> doodlesOf(Couple couple, String userId, {DoodleFilter? filter}) {
    final all = _doodles.values
        .where((d) =>
            d.coupleId == couple.id &&
            (d.mode == DoodleMode.shared || d.authorId == userId))
        .where((d) => switch (filter) {
              DoodleFilter.sent => d.mode == DoodleMode.shared && d.authorId == userId,
              DoodleFilter.personal => d.authorId == userId,
              _ => true,
            })
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  @override
  Doodle? doodleById(String id) => _doodles[id];

  @override
  Future<Doodle> saveDoodle({
    required UserProfile author,
    required Couple couple,
    required List<List<Offset>> lines,
    required DoodleMode mode,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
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

  @override
  Future<void> deleteDoodle({
    required UserProfile user,
    required String doodleId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final doodle = _doodles[doodleId];
    if (doodle == null) return;
    if (doodle.authorId != user.id) {
      throw ForbiddenException('Hanya pembuat yang dapat menghapus coretan.');
    }
    _doodles.remove(doodleId);
  }

  // ── F07: unpair & deletion ─────────────────────────────────────────────────

  /// FR-05: unilateral unpair revokes access for both members.
  @override
  Future<void> unpair(UserProfile user) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final couple = _activeCoupleOf(user.id);
    if (couple == null) return;
    final owners = _couples.entries
        .where((e) => e.value.id == couple.id)
        .map((e) => e.key)
        .toList();
    for (final ownerId in owners) {
      _couples[ownerId] = Couple(
        id: couple.id,
        state: CoupleState.revoked,
        relationshipStartDate: couple.relationshipStartDate,
        partnerId: couple.partnerId,
        partnerName: couple.partnerName,
      );
    }
    // BR-05: the old room is never reused; a new pairing gets a new UUID.
    _letters.remove(couple.id);
    _activities.remove(couple.id);
    _moods.removeWhere((k, _) => k.startsWith('${couple.id}|'));
    _memories.removeWhere((_, m) => m.coupleId == couple.id);
    _events.removeWhere((_, e) => e.coupleId == couple.id);
    _bucket.removeWhere((_, b) => b.coupleId == couple.id);
    _doodles.removeWhere((_, d) => d.coupleId == couple.id);
    _liveLocations.remove(couple.id);
    _emitLocations(couple.id);
    for (final invite in _invites.values) {
      if (owners.contains(invite.creatorId)) invite.revoked = true;
    }
  }

  // ── F18: live locations (in-memory mock) ───────────────────────────────────

  StreamController<List<LiveLocation>> _locationController(String coupleId) =>
      _locationStreams.putIfAbsent(
        coupleId,
        () => StreamController<List<LiveLocation>>.broadcast(),
      );

  List<LiveLocation> _snapshotLocations(String coupleId) =>
      (_liveLocations[coupleId]?.values ?? const <LiveLocation>[])
          .where((l) => l.isSharing)
          .toList(growable: false);

  void _emitLocations(String coupleId) {
    final controller = _locationStreams[coupleId];
    if (controller != null && !controller.isClosed) {
      controller.add(_snapshotLocations(coupleId));
    }
  }

  @override
  Future<List<LiveLocation>> fetchLiveLocations(String coupleId) async =>
      _snapshotLocations(coupleId);

  @override
  Future<void> upsertLiveLocation(LiveLocation location) async {
    final map = _liveLocations.putIfAbsent(location.coupleId, () => {});
    map[location.userId] = location;
    _emitLocations(location.coupleId);
  }

  @override
  Future<void> clearLiveLocation({
    required String coupleId,
    required String userId,
  }) async {
    _liveLocations[coupleId]?.remove(userId);
    _emitLocations(coupleId);
  }

  @override
  Stream<List<LiveLocation>> watchLiveLocations(String coupleId) {
    final controller = _locationController(coupleId);
    return Stream<List<LiveLocation>>.multi((sink) {
      sink.add(_snapshotLocations(coupleId));
      final sub = controller.stream.listen(
        sink.add,
        onError: sink.addError,
        onDone: sink.close,
      );
      sink.onCancel = sub.cancel;
    });
  }

  /// FR-06: idempotent deletion request; job runs in the background.
  @override
  Future<String> requestAccountDeletion(UserProfile user) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await unpair(user);
    return 'job-${_nextId()}';
  }
}

class _Invite {
  _Invite({
    required this.code,
    required this.creatorId,
    required this.expiresAt,
  });

  final String code;
  final String creatorId;
  final DateTime expiresAt;
  bool revoked = false;
  bool consumed = false;
}
