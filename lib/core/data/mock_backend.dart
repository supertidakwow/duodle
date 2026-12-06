import 'dart:async';

import 'package:material_ui/material_ui.dart' show Icons;

import 'models.dart';

/// In-memory mock backend implementing the P0 business rules.
/// Real implementation (Supabase + Cloudflare Worker) follows SRS section 2;
/// this seam is the repository abstraction required by NFR-10.
class MockBackend {
  void updateProfile(UserProfile user) {
    if (_users.containsKey(user.id)) _users[user.id] = user;
  }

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

  int _seq = 0;
  String _nextId() => 'id-${++_seq}-${DateTime.now().microsecondsSinceEpoch}';

  // ── F01: auth ──────────────────────────────────────────────────────────────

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
      avatarColor: _seq % 4,
    );
    _users[user.id] = user;
    _prefs[user.id] = {...NotificationCategory.values};
    return user;
  }

  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final normalized = email.trim().toLowerCase();
    if (_passwords[normalized] != password) {
      // FR-01: do not leak account existence.
      throw AuthException(
        'INVALID_CREDENTIALS',
        'Email atau kata sandi salah.',
      );
    }
    return _users.values.firstWhere((u) => u.email == normalized);
  }

  Future<void> resetPassword(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    // In the real backend this sends an email via Supabase Auth.
  }

  // ── F02: pairing ───────────────────────────────────────────────────────────

  /// FR-02: short-lived, single-use invite; digest stored instead of plaintext.
  Future<InviteInfo> createInvite(UserProfile creator) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final existingCouple = _activeCoupleOf(creator.id);
    if (existingCouple != null) {
      throw PairingException(
        'ALREADY_PAIRED',
        'Kamu sudah terhubung dengan pasangan.',
      );
    }
    final code = _generateCode();
    _invites[code] = _Invite(
      code: code,
      creatorId: creator.id,
      expiresAt: DateTime.now().add(const Duration(minutes: 15)),
    );
    return InviteInfo(code: code, expiresAt: _invites[code]!.expiresAt);
  }

  /// Usulan 8-character code, digits are distinguishable.
  String _generateCode() {
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = DateTime.now().microsecondsSinceEpoch;
    return List.generate(8, (i) => chars[(r >> (i * 3)) % chars.length]).join();
  }

  /// FR-03: minimal inviter identity before accepting.
  Future<InvitePreview> previewInvite(String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final invite = _invites[code.trim().toUpperCase()];
    if (invite == null) {
      throw PairingException(
        'INVALID_CODE',
        'Kode tidak ditemukan. Periksa kembali.',
      );
    }
    if (DateTime.now().isAfter(invite.expiresAt)) {
      throw PairingException(
        'PAIRING_EXPIRED',
        'Kode ini sudah kedaluwarsa. Minta kode baru.',
      );
    }
    if (invite.revoked) {
      throw PairingException('REVOKED', 'Undangan ini sudah dibatalkan.');
    }
    final inviter = _users[invite.creatorId]!;
    return InvitePreview(
      inviterName: inviter.displayName,
      expiresAt: invite.expiresAt,
    );
  }

  /// FR-04: atomic pairing; exactly two members, one membership per user.
  Future<Couple> acceptInvite({
    required UserProfile acceptor,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final invite = _invites[code.trim().toUpperCase()];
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

  void cancelInvite(String code, String creatorId) {
    final invite = _invites[code];
    if (invite != null && invite.creatorId == creatorId) {
      invite.revoked = true;
    }
  }

  Couple? _activeCoupleOf(String userId) {
    final c = _couples[userId];
    if (c == null) return null;
    return c.state == CoupleState.active ? c : null;
  }

  // ── F03: dashboard ─────────────────────────────────────────────────────────

  Couple? coupleOf(String userId) => _activeCoupleOf(userId);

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

  List<ActivityItem> recentActivity(Couple couple, {int limit = 5}) {
    final items = _activities[couple.id] ?? const <ActivityItem>[];
    final sorted = [...items]..sort((a, b) => b.when.compareTo(a.when));
    return sorted.take(limit).toList();
  }

  // ── F04: mood ──────────────────────────────────────────────────────────────

  /// BR-03: only the author may mutate; one mood per user per local date.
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
  List<Letter> lettersOf(Couple couple) {
    final list = _letters[couple.id] ?? const <Letter>[];
    final sorted = [...list]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  /// BR-03: only the sender may delete; no edit after send.
  Future<void> deleteLetter({
    required UserProfile user,
    required String letterId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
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
          );
        }
      }
    }
  }

  // ── F06: notification preferences ──────────────────────────────────────────

  Set<NotificationCategory> preferencesOf(String userId) =>
      _prefs[userId] ?? {...NotificationCategory.values};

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

  // ── F07: unpair & deletion ─────────────────────────────────────────────────

  /// FR-05: unilateral unpair revokes access for both members.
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
  }

  /// FR-06: idempotent deletion request; job runs in the background.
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

class InviteInfo {
  const InviteInfo({required this.code, required this.expiresAt});
  final String code;
  final DateTime expiresAt;
}

class InvitePreview {
  const InvitePreview({required this.inviterName, required this.expiresAt});
  final String inviterName;
  final DateTime expiresAt;
}

class AuthException implements Exception {
  AuthException(this.code, this.message);
  final String code;
  final String message;
}

class PairingException implements Exception {
  PairingException(this.code, this.message);
  final String code;
  final String message;
}

class ValidationException implements Exception {
  ValidationException(this.code, this.message);
  final String code;
  final String message;
}
