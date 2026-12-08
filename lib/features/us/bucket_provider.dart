import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';

/// F10 / FR-17: shared bucket list. Both members may add, complete, edit and
/// delete; stale writes raise a conflict (FR-25).
class BucketNotifier extends StateNotifier<List<BucketItem>> {
  BucketNotifier(this._ref) : super(const []) {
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
    state = _ref.read(backendProvider).bucketItemsOf(couple);
  }

  Future<void> add(String title) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) return;
    await _ref.read(backendProvider).addBucketItem(
      author: user,
      couple: couple,
      title: title,
    );
    _refresh();
  }

  Future<void> toggle(BucketItem item) async {
    final user = _ref.read(sessionProvider).user;
    if (user == null) return;
    await _ref.read(backendProvider).updateBucketItem(
      itemId: item.id,
      expectedVersion: item.version,
      completed: !item.done,
      completedBy: user.id,
    );
    _refresh();
  }

  Future<void> rename(BucketItem item, String title) async {
    await _ref.read(backendProvider).updateBucketItem(
      itemId: item.id,
      expectedVersion: item.version,
      title: title,
    );
    _refresh();
  }

  Future<void> delete(String itemId) async {
    await _ref.read(backendProvider).deleteBucketItem(itemId: itemId);
    _refresh();
  }

  void refresh() => _refresh();
}

final bucketProvider =
    StateNotifierProvider<BucketNotifier, List<BucketItem>>((ref) {
      return BucketNotifier(ref);
    });
