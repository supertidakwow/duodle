import 'dart:async';
import 'dart:typed_data';

import 'package:synchronized/synchronized.dart';
import 'package:material_ui/material_ui.dart' show Offset;
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthException, PostgrestException;

import 'errors.dart';
import 'local_journal.dart';
import '../media/room_keys.dart';
import '../notifications/push_service.dart';

import 'backend.dart';
import 'models.dart';

/// Supabase-backed repository: auth, profiles, room membership, pairing RPCs
/// Kenangan dienkripsi lokal. Konten lain hanya tersedia dalam sesi ini.
class SupabaseBackend implements DuodleBackend {
  SupabaseBackend(this._client);

  final SupabaseClient _client;
  LocalJournal? _journal;
  final _roomLock = Lock();
  LocalJournal get _content {
    final journal = _journal;
    if (journal == null ||
        journal.vault.user != _uid ||
        journal.vault.room != _couple?.id) {
      throw StateError('Ruang tidak aktif.');
    }
    return journal;
  }

  @override
  bool get memoryReadFailed => _journal?.vault.readFailed ?? false;

  @override
  bool moodVisible = true;
  @override
  bool notificationPreview = false;
  @override
  bool vibration = true;
  @override
  bool appLockEnabled = false;

  UserProfile? _me;
  final Map<String, UserProfile> _users = {};
  Couple? _couple;
  InviteInfo? _invite;
  final Map<String, String> _inviteIds = {};
  Set<NotificationCategory> _prefs = {...NotificationCategory.values};

  String? get _uid => _client.auth.currentUser?.id;

  static DateTime? _dateOf(Object? value) {
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  static UserProfile _profileOf(Map<String, dynamic> row) => UserProfile(
    id: row['user_id'] as String,
    displayName: (row['display_name'] as String?) ?? 'Pengguna Duodle',
    email: '', // not stored in profiles; the auth user carries it
    username: row['username'] as String?,
  );

  static String _handleFor(String name) {
    final base = name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return base.isEmpty ? 'kamu' : base;
  }

  Never _pairingError(Object error) {
    final code = switch (error) {
      'RATE_LIMITED' => 'RATE_LIMITED',
      'INVITE_UNAVAILABLE' => 'INVALID_CODE',
      'LEAVE_CURRENT_ROOM_FIRST' => 'ALREADY_PAIRED',
      'ALREADY_PAIRED' => 'ALREADY_PAIRED',
      'UNAUTHENTICATED' => 'UNAUTHENTICATED',
      'ROOM_UNAVAILABLE' => 'USED_OR_REVOKED',
      _ => 'UNKNOWN',
    };
    throw PairingException(code, '$error');
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'display_name': displayName.trim()},
      );
      final user = res.user;
      if (user == null) {
        throw AuthException(
          'EMAIL_CONFIRM_REQUIRED',
          'Cek email untuk menyelesaikan pendaftaran.',
        );
      }
      final profile = UserProfile(
        id: user.id,
        displayName: displayName.trim(),
        email: user.email ?? email.trim().toLowerCase(),
        username: _handleFor(displayName),
      );
      // The signup trigger inserts the profile row; fill it only with a
      if (res.session != null) {
        await _client
            .from('profiles')
            .update({
              'display_name': profile.displayName,
              'username': profile.username,
            })
            .eq('user_id', user.id);
      }
      _me = profile;
      _users[profile.id] = profile;
      return profile;
    } on AuthApiException catch (e) {
      throw AuthException(e.code ?? 'AUTH', e.message);
    }
  }

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = res.user!;
      final row = await _client
          .from('profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      final profile = row == null
          ? UserProfile(
              id: user.id,
              displayName: 'Pengguna Duodle',
              email: user.email ?? '',
            )
          : UserProfile(
              id: user.id,
              displayName: row['display_name'] as String? ?? 'Pengguna Duodle',
              email: user.email ?? '',
              username: row['username'] as String?,
            );
      _me = profile;
      _users[profile.id] = profile;
      await syncRoom();
      await _loadPreferences();
      return profile;
    } on AuthApiException catch (e) {
      throw AuthException(e.code ?? 'AUTH', e.message);
    }
  }

  /// The SDK restores its session; expose the profile for room resolution.
  @override
  Future<UserProfile?> restoredUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    final profile = row == null
        ? UserProfile(
            id: user.id,
            displayName: 'Pengguna Duodle',
            email: user.email ?? '',
          )
        : UserProfile(
            id: user.id,
            displayName: row['display_name'] as String? ?? 'Pengguna Duodle',
            email: user.email ?? '',
            username: row['username'] as String?,
          );
    _me = profile;
    _users[profile.id] = profile;
    return profile;
  }

  @override
  Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(email.trim());
  }

  @override
  Future<void> changePassword({
    required String email,
    required String current,
    required String next,
  }) async {
    if (next.length < 8) {
      throw ValidationException('WEAK_PASSWORD', 'Minimal 8 karakter.');
    }
    try {
      // Reauth first, then set the new password.
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: current,
      );
      await _client.auth.updateUser(UserAttributes(password: next));
    } on AuthApiException {
      throw AuthException('INVALID_CREDENTIALS', 'Kata sandi salah.');
    }
  }

  @override
  Future<void> logout() async {
    try {
      await PushService.instance.unregisterCurrentToken();
    } catch (_) {
      // Never block logout on push token cleanup.
    }
    try {
      await _client.auth.signOut();
    } catch (_) {
      try {
        await _client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // Proceed to clear local private state even offline or after user deletion.
      }
    } finally {
      _me = null;
      _journal = null;
      _couple = null;
      _invite = null;
      _users.clear();
      _inviteIds.clear();
    }
  }

  // ── Pairing & room ────────────────────────────────────────────────────────

  @override
  Future<void> syncRoom() => _roomLock.synchronized(_syncRoom);

  Future<void> _syncRoom() async {
    final uid = _uid;
    if (uid == null) return;
    final membership = await _client
        .from('couple_members')
        .select('couple_id, slot')
        .eq('user_id', uid)
        .isFilter('left_at', null)
        .maybeSingle();
    if (membership == null) {
      _journal = null;
      _couple = null;
      return;
    }
    final coupleId = membership['couple_id'] as String;
    final room = await _client
        .from('couples')
        .select()
        .eq('id', coupleId)
        .single();
    final members = await _client
        .from('couple_members')
        .select('user_id, slot')
        .eq('couple_id', coupleId)
        .isFilter('left_at', null);
    String? partnerId;
    for (final m in members) {
      final id = m['user_id'] as String;
      if (id != uid) partnerId = id;
    }
    String? partnerName;
    if (partnerId != null) {
      final row = await _client
          .from('profiles')
          .select()
          .eq('user_id', partnerId)
          .maybeSingle();
      if (row != null) {
        final p = _profileOf(row);
        _users[p.id] = p;
        partnerName = p.displayName;
      }
    }
    if (uid != _uid) return;
    if (_journal?.vault.user != uid || _journal?.vault.room != coupleId) {
      final journal = LocalJournal(RoomKeys(_client, uid, coupleId).vault);
      await journal.restore();
      if (uid != _uid) return;
      _journal = journal;
    } else if (_journal!.vault.readFailed) {
      await _journal!.restore();
      if (uid != _uid) return;
    }
    _couple = Couple(
      id: coupleId,
      state: switch (room['status'] as String?) {
        'active' => CoupleState.active,
        'ended' => CoupleState.revoked,
        _ => CoupleState.pending,
      },
      relationshipStartDate: _dateOf(room['relationship_date']),
      partnerId: partnerId,
      partnerName: partnerName,
    );
  }

  @override
  Couple? coupleOf(String userId) => userId == _me?.id ? _couple : null;

  @override
  UserProfile? userOf(String userId) => _users[userId];

  @override
  void updateProfile(UserProfile user) {
    _users[user.id] = user;
    if (_me?.id == user.id) _me = user;
    // Fire-and-forget; RLS limits the row to its owner.
    unawaited(
      _client
          .from('profiles')
          .update({'display_name': user.displayName})
          .eq('user_id', user.id)
          .then((_) {}, onError: (_) {}),
    );
  }

  @override
  Future<InviteInfo> createInvite(UserProfile creator) async {
    final data = await _client.rpc('create_pairing_invite');
    final map = (data as Map).cast<String, dynamic>();
    if (map['ok'] != true) _pairingError(map['error']);
    final invite = InviteInfo(
      code: map['code'] as String,
      expiresAt: DateTime.parse(map['expires_at'] as String).toLocal(),
    );
    _invite = invite;
    await syncRoom();
    return invite;
  }

  @override
  InviteInfo? pendingInviteOf(String userId) {
    final invite = _invite;
    if (invite == null) return null;
    if (DateTime.now().isAfter(invite.expiresAt)) return null;
    return invite;
  }

  @override
  Future<InvitePreview> previewInvite(String code) async {
    final normalized = code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final data = await _client.rpc(
      'preview_pairing_invite',
      params: {'p_code': normalized},
    );
    final map = (data as Map).cast<String, dynamic>();
    if (map['ok'] != true) _pairingError(map['error']);
    _inviteIds[normalized] = map['invite_id'] as String;
    return InvitePreview(
      inviterName: map['inviter_name'] as String? ?? 'Pasanganmu',
      expiresAt: DateTime.parse(map['expires_at'] as String).toLocal(),
    );
  }

  @override
  Future<Couple> acceptInvite({
    required UserProfile acceptor,
    required String code,
  }) async {
    final normalized = code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final inviteId = _inviteIds[normalized];
    if (inviteId == null) {
      throw PairingException(
        'INVALID_CODE',
        'Kode belum diperiksa. Masukkan ulang kodenya.',
      );
    }
    final data = await _client.rpc(
      'accept_pairing_invite',
      params: {'p_code': normalized, 'p_invite_id': inviteId},
    );
    final map = (data as Map).cast<String, dynamic>();
    if (map['ok'] != true) _pairingError(map['error']);
    _inviteIds.remove(normalized);
    await syncRoom();
    final couple = _couple;
    if (couple == null) {
      throw PairingException('UNKNOWN', 'Ruang belum terbaca. Coba lagi.');
    }
    return couple;
  }

  @override
  void cancelInvite(String code, String creatorId) {
    final coupleId = _couple?.id;
    _invite = null;
    if (coupleId == null) return;
    unawaited(
      _client
          .rpc('cancel_pairing_invite', params: {'p_couple_id': coupleId})
          .then((_) {}, onError: (_) {}),
    );
  }

  @override
  Future<void> unpair(UserProfile user) async {
    final coupleId = _couple?.id;
    if (coupleId == null) return;
    final data = await _client.rpc('unpair', params: {'p_couple_id': coupleId});
    final map = (data as Map).cast<String, dynamic>();
    if (map['ok'] != true) _pairingError(map['error']);
    _journal = null;
    _couple = null;
    _invite = null;
  }

  static Object mapAccountDeletionError({
    required int status,
    String? code,
  }) {
    if (code == 'REAUTH_REQUIRED' || status == 401 || status == 403) {
      return AuthException(
        'REAUTH_REQUIRED',
        'Masuk ulang terlebih dahulu sebelum menghapus akun.',
      );
    }
    if (code == 'UPLOAD_RECONCILIATION_REQUIRED') {
      return ConflictException(
        'Selesaikan unggahan tertunda terlebih dahulu sebelum menghapus akun.',
      );
    }
    return StateError('Gagal menghapus akun. Coba lagi nanti.');
  }

  @override
  Future<String> requestAccountDeletion(UserProfile user) async {
    if (_client.auth.currentSession == null ||
        _client.auth.currentUser?.id != user.id) {
      throw AuthException(
        'UNAUTHENTICATED',
        'Sesi tidak valid. Masuk kembali lalu coba lagi.',
      );
    }
    const maxBatches = 50;
    for (var attempt = 0; attempt < maxBatches; attempt++) {
      final FunctionResponse response;
      try {
        response = await _client.functions
            .invoke(
              'delete-account',
              body: const {'confirm': 'DELETE_MY_ACCOUNT'},
            )
            .timeout(const Duration(seconds: 60));
      } on FunctionException catch (e) {
        final details = e.details;
        final code = details is Map ? details['error']?.toString() : null;
        throw mapAccountDeletionError(status: e.status, code: code);
      }
      final data = response.data;
      if (response.status == 202 || (data is Map && data['retry'] == true)) {
        continue;
      }
      if (response.status == 200 && data is Map && data['ok'] == true) {
        return (data['status'] ?? 'deleted').toString();
      }
      throw StateError('Gagal menghapus akun. Coba lagi nanti.');
    }
    throw ConflictException(
      'Masih ada media yang sedang dihapus. Ulangi penghapusan akun.',
    );
  }

  // ── Preferences ──────────────────────────────────────────────────────────

  Future<void> _loadPreferences() async {
    final uid = _uid;
    if (uid == null) return;
    final rows = await _client
        .from('notification_preferences')
        .select('category, enabled')
        .eq('user_id', uid);
    final prefs = <NotificationCategory>{};
    for (final row in rows) {
      if (row['enabled'] != true) continue;
      for (final c in NotificationCategory.values) {
        if (c.name == row['category']) prefs.add(c);
      }
    }
    // Absent rows mean the schema default (enabled).
    if (rows.isEmpty) prefs.addAll(NotificationCategory.values);
    _prefs = prefs;
  }

  @override
  Set<NotificationCategory> preferencesOf(String userId) => _prefs;

  @override
  void setPreference(
    String userId,
    NotificationCategory category,
    bool enabled,
  ) {
    enabled ? _prefs.add(category) : _prefs.remove(category);
    unawaited(
      _client
          .from('notification_preferences')
          .upsert({
            'user_id': userId,
            'category': category.name,
            'enabled': enabled,
          })
          .then((_) {}, onError: (_) {}),
    );
  }

  // Konten lokal dibatasi berdasarkan akun dan ruang aktif.

  @override
  int daysTogether(Couple couple) => _content.daysTogether(couple);

  @override
  List<MoodEntry> todaysMoods(Couple couple) => _content.todaysMoods(couple);

  @override
  Future<MoodEntry> upsertMood({
    required UserProfile author,
    required Couple couple,
    required MoodCode mood,
    String? note,
  }) => _content.upsertMood(
    author: author,
    couple: couple,
    mood: mood,
    note: note,
  );

  @override
  Future<void> deleteMood({
    required UserProfile author,
    required Couple couple,
  }) => _content.deleteMood(author: author, couple: couple);

  @override
  Future<Letter> sendLetter({
    required UserProfile sender,
    required Couple couple,
    required String body,
    String? operationUuid,
  }) => _content.sendLetter(
    sender: sender,
    couple: couple,
    body: body,
    operationUuid: operationUuid,
  );

  @override
  List<Letter> lettersOf(Couple couple) => _content.lettersOf(couple);

  @override
  Letter? letterById(String letterId) => _content.letterById(letterId);

  @override
  Future<void> deleteLetter({
    required UserProfile user,
    required String letterId,
  }) => _content.deleteLetter(user: user, letterId: letterId);

  @override
  void markRead(String letterId) => _content.markRead(letterId);

  @override
  List<Memory> memoriesOf(Couple couple) => _content.memoriesOf(couple);

  @override
  Memory? memoryById(String id) => _content.memoryById(id);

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
  }) => _content.addMemory(
    author: author,
    couple: couple,
    memoryDate: memoryDate,
    title: title,
    caption: caption,
    photos: photos,
    share: share,
    tags: tags,
  );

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
  }) => _content.updateMemory(
    user: user,
    memoryId: memoryId,
    expectedVersion: expectedVersion,
    memoryDate: memoryDate,
    title: title,
    caption: caption,
    photos: photos,
    share: share,
    tags: tags,
  );

  @override
  Future<void> deleteMemory({
    required UserProfile user,
    required String memoryId,
  }) => _content.deleteMemory(user: user, memoryId: memoryId);

  @override
  List<CalendarEvent> eventsOf(Couple couple) => _content.eventsOf(couple);

  @override
  CalendarEvent? eventById(String id) => _content.eventById(id);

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
  }) => _content.upsertEvent(
    author: author,
    couple: couple,
    title: title,
    localDate: localDate,
    note: note,
    startTime: startTime,
    reminderAt: reminderAt,
    eventId: eventId,
    expectedVersion: expectedVersion,
  );

  @override
  Future<void> deleteEvent({required String eventId}) =>
      _content.deleteEvent(eventId: eventId);

  @override
  List<BucketItem> bucketItemsOf(Couple couple) =>
      _content.bucketItemsOf(couple);

  @override
  BucketItem? bucketById(String id) => _content.bucketById(id);

  @override
  Future<BucketItem> addBucketItem({
    required UserProfile author,
    required Couple couple,
    required String title,
  }) => _content.addBucketItem(author: author, couple: couple, title: title);

  @override
  Future<BucketItem> updateBucketItem({
    required String itemId,
    required int expectedVersion,
    String? title,
    bool? completed,
    String? completedBy,
  }) => _content.updateBucketItem(
    itemId: itemId,
    expectedVersion: expectedVersion,
    title: title,
    completed: completed,
    completedBy: completedBy,
  );

  @override
  Future<void> deleteBucketItem({required String itemId}) =>
      _content.deleteBucketItem(itemId: itemId);

  @override
  List<Doodle> doodlesOf(
    Couple couple,
    String userId, {
    DoodleFilter? filter,
  }) => _content.doodlesOf(couple, userId, filter: filter);

  @override
  Doodle? doodleById(String id) => _content.doodleById(id);

  @override
  Future<Doodle> saveDoodle({
    required UserProfile author,
    required Couple couple,
    required List<List<Offset>> lines,
    required DoodleMode mode,
  }) => _content.saveDoodle(
    author: author,
    couple: couple,
    lines: lines,
    mode: mode,
  );

  @override
  Future<void> deleteDoodle({
    required UserProfile user,
    required String doodleId,
  }) => _content.deleteDoodle(user: user, doodleId: doodleId);

  // ── F18: opt-in real-time live locations ──────────────────────────────────

  @override
  Future<List<LiveLocation>> fetchLiveLocations(String coupleId) async {
    final rows = await _client
        .from('live_locations')
        .select()
        .eq('couple_id', coupleId);
    return [
      for (final row in rows)
        LiveLocation.fromMap((row as Map).cast<String, dynamic>()),
    ];
  }

  @override
  Future<void> upsertLiveLocation(LiveLocation location) async {
    await _client
        .from('live_locations')
        .upsert(location.toUpsertMap(), onConflict: 'couple_id,user_id');
  }

  @override
  Future<void> clearLiveLocation({
    required String coupleId,
    required String userId,
  }) async {
    await _client
        .from('live_locations')
        .delete()
        .eq('couple_id', coupleId)
        .eq('user_id', userId);
  }

  @override
  Stream<List<LiveLocation>> watchLiveLocations(String coupleId) {
    late final StreamController<List<LiveLocation>> controller;
    RealtimeChannel? channel;
    var active = true;

    Future<void> pull() async {
      if (!active || controller.isClosed) return;
      try {
        final rows = await fetchLiveLocations(coupleId);
        if (active && !controller.isClosed) controller.add(rows);
      } catch (e, st) {
        if (active && !controller.isClosed) controller.addError(e, st);
      }
    }

    controller = StreamController<List<LiveLocation>>(
      onListen: () {
        unawaited(pull());
        channel = _client
            .channel('live-locations-$coupleId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'live_locations',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'couple_id',
                value: coupleId,
              ),
              callback: (_) => unawaited(pull()),
            )
            .subscribe();
      },
      onCancel: () async {
        active = false;
        final current = channel;
        channel = null;
        if (current != null) {
          await _client.removeChannel(current);
        }
      },
    );
    return controller.stream;
  }
}
