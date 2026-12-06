import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_backend.dart';
import '../data/models.dart';

/// Session state: unauthenticated → authenticated (paired or unpaired).
enum SessionPhase { unauthenticated, authenticated }

class SessionState {
  const SessionState({
    this.user,
    this.couple,
    this.phase = SessionPhase.unauthenticated,
    this.offline = false,
  });

  final UserProfile? user;
  final Couple? couple;
  final SessionPhase phase;
  final bool offline;

  bool get isPaired => couple?.state == CoupleState.active;

  SessionState copyWith({
    UserProfile? user,
    Couple? couple,
    SessionPhase? phase,
    bool? offline,
  }) => SessionState(
    user: user ?? this.user,
    couple: couple ?? this.couple,
    phase: phase ?? this.phase,
    offline: offline ?? this.offline,
  );

  /// Clears session AND cached private data (SEC-07 / FR-01).
  SessionState cleared() =>
      const SessionState(phase: SessionPhase.unauthenticated);
}

class SessionController extends StateNotifier<SessionState> {
  SessionController(this._backend) : super(const SessionState());

  final MockBackend _backend;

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
    final couple = _backend.coupleOf(user.id);
    state = SessionState(
      user: user,
      couple: couple,
      phase: SessionPhase.authenticated,
    );
  }

  Future<void> sendPasswordReset(String email) => _backend.resetPassword(email);

  Future<void> refreshCouple() async {
    final user = state.user;
    if (user == null) return;
    final couple = _backend.coupleOf(user.id);
    state = state.copyWith(couple: couple);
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

  void updateDisplayName(String name) {
    final user = state.user;
    if (user == null || name.trim().isEmpty) return;
    final updated = user.copyWith(displayName: name.trim());
    _backend.updateProfile(updated);
    state = state.copyWith(user: updated);
  }

  Future<void> setOffline(bool offline) async {
    state = state.copyWith(offline: offline);
  }

  /// FR-01: logout clears session and account cache.
  Future<void> logout() async {
    state = state.cleared();
  }

  /// FR-05/FR-06: unpair or delete; access revoked for both members.
  Future<void> unpair() async {
    final user = state.user;
    if (user != null) await _backend.unpair(user);
    await logout();
  }

  Future<void> deleteAccount() async {
    final user = state.user;
    if (user != null) await _backend.requestAccountDeletion(user);
    await logout();
  }
}

final backendProvider = Provider<MockBackend>((ref) => MockBackend());

final sessionProvider = StateNotifierProvider<SessionController, SessionState>((
  ref,
) {
  return SessionController(ref.read(backendProvider));
});
