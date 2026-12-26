import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show ChangeNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../config/feature_flags.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../data/supabase_backend.dart';
import '../location/live_location_controller.dart';

/// Session state: unauthenticated → authenticated (paired or unpaired).
enum SessionPhase { unauthenticated, authenticated }

class SessionState {
  const SessionState({
    this.user,
    this.couple,
    this.phase = SessionPhase.unauthenticated,
    this.coverImage,
    this.pendingInvite,
  });

  final UserProfile? user;
  final Couple? couple;
  final SessionPhase phase;

  /// SC-07: an invite this user created that the partner has not joined.
  /// NAV-01 resumes the waiting screen instead of dropping back to SC-06.
  final InviteInfo? pendingInvite;

  /// Optional background photo of the Us header (picked via image picker,
  /// session-scoped until the backend persists media_objects).
  final Uint8List? coverImage;

  bool get isPaired => couple?.state == CoupleState.active;

  /// SC-06/SC-07: signed in, no active room.
  bool get isUnpaired =>
      phase == SessionPhase.authenticated && couple?.state != CoupleState.active;

  SessionState copyWith({
    UserProfile? user,
    Couple? couple,
    SessionPhase? phase,
    Uint8List? coverImage,
    InviteInfo? pendingInvite,
    bool removeCover = false,
    bool clearInvite = false,
  }) => SessionState(
    user: user ?? this.user,
    couple: couple ?? this.couple,
    phase: phase ?? this.phase,
    coverImage: removeCover ? null : (coverImage ?? this.coverImage),
    pendingInvite: clearInvite ? null : (pendingInvite ?? this.pendingInvite),
  );

  /// Clears session AND cached private data (SEC-07 / FR-01).
  SessionState cleared() =>
      const SessionState(phase: SessionPhase.unauthenticated);
}

/// NAV-01: GoRouter re-evaluates its redirect whenever the session changes.
/// Screens must not hardcode post-action destinations — the guard owns them.
class SessionRefresh extends ChangeNotifier {
  void pulse() => notifyListeners();
}

class SessionController extends StateNotifier<SessionState> {
  SessionController(
    this._backend,
    this._refresh, {
    this._onBeforeSessionEnd,
  }) : super(const SessionState());

  final DuodleBackend _backend;
  final SessionRefresh _refresh;
  final Future<void> Function()? _onBeforeSessionEnd;

  @override
  set state(SessionState value) {
    super.state = value;
    _refresh.pulse();
  }

  /// SC-00 bootstrap: resolve session + membership. A network failure here
  /// is NOT a logout (NAV-01).
  Future<void> bootstrap() async {
    final user = state.user ?? await _backend.restoredUser();
    if (user == null) return;
    await _backend.syncRoom();
    final couple = _backend.coupleOf(user.id);
    final invite = _backend.pendingInviteOf(user.id);
    state = SessionState(
      user: user,
      couple: couple,
      pendingInvite: invite,
      phase: SessionPhase.authenticated,
    );
  }

  Future<void> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final user = await _backend.register(
      email: email,
      password: password,
      displayName: displayName,
    );
    state = SessionState(user: user, phase: SessionPhase.authenticated);
  }

  Future<void> login({required String email, required String password}) async {
    final user = await _backend.login(email: email, password: password);
    await _backend.syncRoom();
    final couple = _backend.coupleOf(user.id);
    state = SessionState(
      user: user,
      couple: couple,
      pendingInvite: _backend.pendingInviteOf(user.id),
      phase: SessionPhase.authenticated,
    );
  }

  Future<void> sendPasswordReset(String email) => _backend.resetPassword(email);

  /// SC-07: create (or resume) a pending invite for this account.
  Future<InviteInfo> createInvite() async {
    final user = state.user;
    if (user == null) throw StateError('Sesi tidak valid.');
    final invite = await _backend.createInvite(user);
    state = state.copyWith(pendingInvite: invite);
    return invite;
  }

  /// SC-07: cancel/revoke the invite → back to SC-06.
  Future<void> cancelInvite() async {
    final user = state.user;
    final invite = state.pendingInvite;
    if (user != null && invite != null) {
      _backend.cancelInvite(invite.code, user.id);
    }
    state = state.copyWith(clearInvite: true);
  }

  Future<void> refreshCouple() async {
    final user = state.user;
    if (user == null) return;
    await _backend.syncRoom();
    final couple = _backend.coupleOf(user.id);
    state = state.copyWith(
      couple: couple,
      clearInvite: couple?.state == CoupleState.active,
    );
  }

  /// SC-09 accept: the invite is consumed and the room becomes active.
  Future<void> acceptPairing(String code) async {
    final user = state.user;
    if (user == null) return;
    await _backend.acceptInvite(acceptor: user, code: code);
    await refreshCouple();
  }

  Future<void> setRelationshipStart(DateTime date) async {
    final couple = state.couple;
    if (couple == null) return;
    final updated = Couple(
      id: couple.id,
      state: couple.state,
      relationshipStartDate: date,
      partnerId: couple.partnerId,
      partnerName: couple.partnerName,
    );
    state = state.copyWith(couple: updated);
  }

  /// Sets the Us header background photo (session-scoped).
  Future<void> setCoverImage(Uint8List bytes) async {
    state = state.copyWith(coverImage: bytes);
  }

  /// Removes the Us header background photo.
  Future<void> clearCoverImage() async {
    state = state.copyWith(removeCover: true);
  }

  void updateDisplayName(String name) {
    final user = state.user;
    if (user == null || name.trim().isEmpty) return;
    final updated = user.copyWith(displayName: name.trim());
    _backend.updateProfile(updated);
    state = state.copyWith(user: updated);
  }

  Future<void> _stopBeforeEnd() async {
    try {
      await _onBeforeSessionEnd?.call();
    } catch (_) {
      // Never block logout, unpair, or deletion if location cleanup fails.
    }
  }

  /// FR-01: logout clears session and account cache.
  Future<void> logout() async {
    await _stopBeforeEnd();
    await _backend.logout();
    state = state.cleared();
  }

  /// FR-05/FR-06: unpair or delete; access revoked for both members.
  Future<void> unpair() async {
    await _stopBeforeEnd();
    final user = state.user;
    if (user != null) await _backend.unpair(user);
    await logout();
  }

  Future<void> deleteAccount() async {
    await _stopBeforeEnd();
    final user = state.user;
    if (user != null) await _backend.requestAccountDeletion(user);
    await logout();
  }
}

final backendProvider = Provider<DuodleBackend>((ref) {
  return SupabaseBackend(Supabase.instance.client);
});

final sessionRefreshProvider = Provider<SessionRefresh>((ref) {
  final refresh = SessionRefresh();
  ref.onDispose(refresh.dispose);
  return refresh;
});

final StateNotifierProvider<SessionController, SessionState> sessionProvider =
    StateNotifierProvider<SessionController, SessionState>((ref) {
      return SessionController(
        ref.read(backendProvider),
        ref.read(sessionRefreshProvider),
        onBeforeSessionEnd: () =>
            ref.read(liveLocationProvider.notifier).stopSharing(silent: true),
      );
    });

/// Convenience: whether a guarded feature is both flagged on and available
/// for the current session (SC-32/SC-38/SC-42 entries).
final placesEnabledProvider = Provider<bool>(
  (ref) => ref.watch(featureFlagsProvider).places,
);

final homeWidgetEnabledProvider = Provider<bool>(
  (ref) => ref.watch(featureFlagsProvider).homeWidget,
);
