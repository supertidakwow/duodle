import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';

/// FR-08: today's moods of both members; only own mood is mutable.
class MoodsNotifier extends StateNotifier<List<MoodEntry>> {
  MoodsNotifier(this._ref) : super(const []) {
    _refresh();
    // FR-24 / NAV-06: reload when the room or session changes.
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
    state = _ref.read(backendProvider).todaysMoods(couple);
  }

  Future<void> setMood(MoodCode mood, String? note) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) return;
    await _ref
        .read(backendProvider)
        .upsertMood(author: user, couple: couple, mood: mood, note: note);
    _refresh();
  }

  Future<void> deleteOwn() async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) return;
    await _ref.read(backendProvider).deleteMood(author: user, couple: couple);
    _refresh();
  }
}

final moodsProvider = StateNotifierProvider<MoodsNotifier, List<MoodEntry>>((
  ref,
) {
  return MoodsNotifier(ref);
});
