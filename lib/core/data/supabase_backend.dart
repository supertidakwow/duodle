import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:synchronized/synchronized.dart';
import 'package:material_ui/material_ui.dart' show Offset;
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthException, PostgrestException;

import 'errors.dart';
import '../diagnostics/error_reporter.dart';
import 'local_journal.dart';
import 'local_store.dart';
import '../media/room_keys.dart';
import '../notifications/push_service.dart';

import 'backend.dart';
import 'models.dart';

/// Supabase-backed repository: auth, profiles, room membership, pairing RPCs.
/// Kenangan dienkripsi lokal via MemoryVault; konten lain & cache sesi
/// disimpan di Hive CE agar tetap tersedia offline-first.
class SupabaseBackend implements DuodleBackend {
  SupabaseBackend(this._client, {this._storeRoot});

  final SupabaseClient _client;
  final Directory? _storeRoot;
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

  Future<Box<String>> _accountBox(String uid) =>
      LocalStore.openBox(LocalStore.accountBoxName(uid), root: _storeRoot);

  Future<void> _cacheAccount(
    String uid,
    String key,
    Map<String, dynamic>? value,
  ) async {
    try {
      final box = await _accountBox(uid);
      if (value == null) {
        await box.delete(key);
      } else {
        await box.putJson(key, value);
      }
    } catch (_) {}
  }

  Future<void> _persistFlags() async {
    final uid = _me?.id ?? _uid;
    if (uid == null) return;
    await _cacheAccount(uid, 'flags', {
      'moodVisible': _moodVisible,
      'notificationPreview': _notificationPreview,
      'vibration': _vibration,
      'appLockEnabled': _appLockEnabled,
    });
  }

  Future<void> _persistPrefs(String uid) => _cacheAccount(uid, 'prefs', {
    'enabled': [for (final c in _prefs) c.name],
  });

  Future<void> _persistProfile(UserProfile profile) =>
      _cacheAccount(profile.id, 'profile', _userToMap(profile));

  Future<void> _loadCachedAccount(String uid) async {
    try {
      final box = await _accountBox(uid);
      final flags = box.getJson('flags');
      if (flags != null) {
        _moodVisible = flags['moodVisible'] as bool? ?? _moodVisible;
        _notificationPreview =
            flags['notificationPreview'] as bool? ?? _notificationPreview;
        _vibration = flags['vibration'] as bool? ?? _vibration;
        _appLockEnabled = flags['appLockEnabled'] as bool? ?? _appLockEnabled;
      }
      final prefsMap = box.getJson('prefs');
      if (prefsMap != null && prefsMap['enabled'] is List) {
        final names = (prefsMap['enabled'] as List).whereType<String>().toSet();
        _prefs = {
          for (final c in NotificationCategory.values)
            if (names.contains(c.name)) c,
        };
      }
    } catch (_) {}
  }

  Future<UserProfile> _fetchProfile(User user) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    return row == null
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
  }

  Future<Map<String, dynamic>> _pairingRpc(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final data = params == null
        ? await _client.rpc(fn)
        : await _client.rpc(fn, params: params);
    if (data is! Map) {
      throw FormatException('Unexpected $fn response: ${data.runtimeType}');
    }
    final map = data.cast<String, dynamic>();
    if (map['ok'] != true) _pairingError(map['error']);
    return map;
  }

  static Map<String, dynamic> _userToMap(UserProfile u) => {
    'id': u.id,
    'displayName': u.displayName,
    'email': u.email,
    'username': u.username,
    'avatarColor': u.avatarColor,
  };

  static UserProfile _userFromMap(Map<String, dynamic> m) => UserProfile(
    id: m['id'] as String,
    displayName: (m['displayName'] as String?) ?? 'Pengguna Duodle',
    email: (m['email'] as String?) ?? '',
    username: m['username'] as String?,
    avatarColor: m['avatarColor'] as int?,
  );

  static Map<String, dynamic> _coupleToMap(Couple c) => {
    'id': c.id,
    'state': c.state.name,
    'relationshipStartDate': c.relationshipStartDate?.toIso8601String(),
    'partnerId': c.partnerId,
    'partnerName': c.partnerName,
  };

  static Couple _coupleFromMap(Map<String, dynamic> m) => Couple(
    id: m['id'] as String,
    state: CoupleState.values.firstWhere(
      (s) => s.name == m['state'],
      orElse: () => CoupleState.pending,
    ),
    relationshipStartDate: _dateOf(m['relationshipStartDate']),
    partnerId: m['partnerId'] as String?,
    partnerName: m['partnerName'] as String?,
  );

  @override
  bool get memoryReadFailed => _journal?.vault.readFailed ?? false;

  bool _moodVisible = true;
  bool _notificationPreview = false;
  bool _vibration = true;
  bool _appLockEnabled = false;

  @override
  bool get moodVisible => _moodVisible;
  @override
  set moodVisible(bool value) {
    _moodVisible = value;
    unawaited(_persistFlags());
  }

  @override
  bool get notificationPreview => _notificationPreview;
  @override
  set notificationPreview(bool value) {
    _notificationPreview = value;
    unawaited(_persistFlags());
  }

  @override
  bool get vibration => _vibration;
  @override
  set vibration(bool value) {
    _vibration = value;
    unawaited(_persistFlags());
  }

  @override
  bool get appLockEnabled => _appLockEnabled;
  @override
  set appLockEnabled(bool value) {
    _appLockEnabled = value;
    unawaited(_persistFlags());
  }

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

  static AuthException mapAuthError(AuthApiException e) {
    final code = (e.code ?? '').toLowerCase();
    final msg = e.message.toLowerCase();
    if (code == 'email_not_confirmed' || msg.contains('email not confirmed')) {
      return AuthException(
        'EMAIL_NOT_CONFIRMED',
        'Email belum diverifikasi. Cek kotak masuk untuk tautan verifikasi.',
      );
    }
    if (code == 'user_already_exists' || code == 'email_exists') {
      return AuthException(
        'EMAIL_TAKEN',
        'Email ini sudah terdaftar.',
      );
    }
    if (code == 'invalid_credentials' ||
        msg.contains('invalid login credentials')) {
      return AuthException(
        'INVALID_CREDENTIALS',
        'Email atau kata sandi salah.',
      );
    }
    return AuthException(e.code ?? 'AUTH', e.message);
  }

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
      if (user == null || res.session == null) {
        throw AuthException(
          'EMAIL_NOT_CONFIRMED',
          'Cek email untuk menyelesaikan pendaftaran.',
        );
      }
      final profile = UserProfile(
        id: user.id,
        displayName: displayName.trim(),
        email: user.email ?? email.trim().toLowerCase(),
        username: _handleFor(displayName),
      );
      // The signup trigger inserts the profile row; update display_name/username.
      await _client
          .from('profiles')
          .update({
            'display_name': profile.displayName,
            'username': profile.username,
          })
          .eq('user_id', user.id);
      _me = profile;
      _users[profile.id] = profile;
      await _persistProfile(profile);
      return profile;
    } on AuthApiException catch (e) {
      throw mapAuthError(e);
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
      final profile = await _fetchProfile(user);
      _me = profile;
      _users[profile.id] = profile;
      await _persistProfile(profile);
      await syncRoom();
      await _loadPreferences();
      return profile;
    } on AuthApiException catch (e) {
      throw mapAuthError(e);
    }
  }

  /// The SDK restores its session; falls back to cached Hive profile offline.
  @override
  Future<UserProfile?> restoredUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    await _loadCachedAccount(user.id);
    UserProfile profile;
    try {
      profile = await _fetchProfile(user);
      await _persistProfile(profile);
    } catch (e, st) {
      ErrorReporter.recordError('backend.restored_user', e, st);
      final cached = await _accountBox(user.id)
          .then((box) => box.getJson('profile'))
          .catchError((_) => null);
      if (cached != null) {
        profile = _userFromMap(cached);
      } else {
        final fallbackName =
            user.userMetadata?['display_name'] as String? ?? 'Pengguna Duodle';
        profile = UserProfile(
          id: user.id,
          displayName: fallbackName,
          email: user.email ?? '',
        );
      }
    }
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
      final uid = _me?.id ?? _uid;
      await _journal?.close();
      if (uid != null) {
        try {
          await LocalStore.deleteBox(
            LocalStore.accountBoxName(uid),
            root: _storeRoot,
          );
        } catch (_) {}
      }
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
    try {
      final membership = await _client
          .from('couple_members')
          .select('couple_id, slot')
          .eq('user_id', uid)
          .isFilter('left_at', null)
          .maybeSingle();
      if (membership == null) {
        await _journal?.purge();
        _journal = null;
        _couple = null;
        await _cacheAccount(uid, 'couple', null);
        await _cacheAccount(uid, 'partner', null);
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
      UserProfile? partnerProfile;
      if (partnerId != null) {
        final row = await _client
            .from('profiles')
            .select()
            .eq('user_id', partnerId)
            .maybeSingle();
        if (row != null) {
          partnerProfile = _profileOf(row);
          _users[partnerProfile.id] = partnerProfile;
        }
      }
      if (uid != _uid) return;
      final couple = Couple(
        id: coupleId,
        state: switch (room['status'] as String?) {
          'active' => CoupleState.active,
          'ended' => CoupleState.revoked,
          _ => CoupleState.pending,
        },
        relationshipStartDate: _dateOf(room['relationship_date']),
        partnerId: partnerId,
        partnerName: partnerProfile?.displayName,
      );
      await _cacheAccount(uid, 'couple', _coupleToMap(couple));
      await _cacheAccount(
        uid,
        'partner',
        partnerProfile == null ? null : _userToMap(partnerProfile),
      );
      await _openJournal(uid, coupleId);
      if (uid != _uid) return;
      _couple = couple;
    } catch (e, st) {
      ErrorReporter.recordError('backend.sync_room', e, st);
      // Offline fallback: restore cached room + partner + local Hive journal.
      try {
        final box = await _accountBox(uid);
        final cachedCouple = box.getJson('couple');
        if (cachedCouple == null) {
          _couple = null;
          return;
        }
        final cachedPartner = box.getJson('partner');
        if (cachedPartner != null) {
          final p = _userFromMap(cachedPartner);
          _users[p.id] = p;
        }
        final couple = _coupleFromMap(cachedCouple);
        await _openJournal(uid, couple.id);
        if (uid != _uid) return;
        _couple = couple;
      } catch (_) {
        _couple = null;
      }
    }
  }

  Future<void> _openJournal(String uid, String coupleId) async {
    if (_journal?.vault.user != uid || _journal?.vault.room != coupleId) {
      final journal = LocalJournal(
        RoomKeys(_client, uid, coupleId).vault,
        storeRoot: _storeRoot,
      );
      await journal.restore();
      if (uid != _uid) {
        await journal.close();
        return;
      }
      await _journal?.close();
      _journal = journal;
    } else if (_journal!.vault.readFailed) {
      await _journal!.restore();
    }
  }

  @override
  Couple? coupleOf(String userId) => userId == _me?.id ? _couple : null;

  @override
  UserProfile? userOf(String userId) => _users[userId];

  @override
  void updateProfile(UserProfile user) {
    _users[user.id] = user;
    if (_me?.id == user.id) _me = user;
    unawaited(_persistProfile(user));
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
    final map = await _pairingRpc('create_pairing_invite');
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
    final map = await _pairingRpc(
      'preview_pairing_invite',
      {'p_code': normalized},
    );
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
    await _pairingRpc(
      'accept_pairing_invite',
      {'p_code': normalized, 'p_invite_id': inviteId},
    );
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
    await _pairingRpc('unpair', {'p_couple_id': coupleId});
    await _journal?.purge();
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
        await _journal?.purge();
        _journal = null;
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
    try {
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
      await _persistPrefs(uid);
    } catch (_) {
      // Offline: retain cached preferences hydrated in _loadCachedAccount.
    }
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
    unawaited(_persistPrefs(userId));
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
