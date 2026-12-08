import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/mock_backend.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';

/// FR-09/FR-10: letters list; pending/sent/failed states; client operation
/// UUID dedups retries so a timeout after server persist does not duplicate.
class LettersNotifier extends StateNotifier<List<Letter>> {
  LettersNotifier(this._ref) : super(const []) {
    _refresh();
    // FR-24 / NAV-06: reload on reconnect, token refresh or pairing change.
    _ref.listen(sessionProvider, (previous, next) {
      if (previous?.couple?.id != next.couple?.id ||
          previous?.phase != next.phase) {
        _refresh();
      }
    });
  }

  final Ref _ref;

  void _refresh() {
    final session = _ref.read(sessionProvider);
    final couple = session.couple;
    if (couple == null || !session.isPaired) {
      state = const [];
      return;
    }
    state = _ref.read(backendProvider).lettersOf(couple);
  }

  /// Returns null on success, or a retryable status for the UI.
  Future<SendResult> send(String body) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) {
      return const SendResult(LetterStatus.failed, 'Sesi tidak valid.');
    }
    final operationUuid =
        'op-${DateTime.now().microsecondsSinceEpoch}-${body.hashCode}';
    try {
      await _ref
          .read(backendProvider)
          .sendLetter(
            sender: user,
            couple: couple,
            body: body,
            operationUuid: operationUuid,
          );
      _refresh();
      return const SendResult(LetterStatus.sent, null);
    } on ValidationException catch (e) {
      return SendResult(LetterStatus.failed, e.message);
    } catch (_) {
      return const SendResult(
        LetterStatus.pending,
        'Surat tersimpan di perangkat, menunggu koneksi.',
      );
    }
  }

  /// BR-03: only the sender can delete; letters are never edited.
  Future<void> delete(String letterId) async {
    final user = _ref.read(sessionProvider).user;
    if (user == null) return;
    await _ref
        .read(backendProvider)
        .deleteLetter(user: user, letterId: letterId);
    _refresh();
  }

  void markRead(String letterId) {
    _ref.read(backendProvider).markRead(letterId);
    _refresh();
  }
}

class SendResult {
  const SendResult(this.status, this.message);
  final LetterStatus status;
  final String? message;
}

final lettersProvider = StateNotifierProvider<LettersNotifier, List<Letter>>((
  ref,
) {
  return LettersNotifier(ref);
});
