import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/models.dart';
import '../../core/media/b2_upload.dart';
import '../../core/session/session_controller.dart';

/// F08 / FR-13–FR-15, FR-26: memory timeline. Reads are scoped to the active
/// couple; author-only mutations are enforced by the backend seam.
class MemoriesNotifier extends StateNotifier<List<Memory>> {
  MemoriesNotifier(this._ref) : super(const []) {
    _refresh();
    // FR-24 / NAV-06: reload when the room or session changes.
    _ref.listen(sessionProvider, (previous, next) {
      if (previous != next) {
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
    state = _ref.read(backendProvider).memoriesOf(couple);
  }

  /// FR-26: 0–10 photos; a note-only memory needs text or a title.
  Future<Memory> add({
    required DateTime memoryDate,
    String? title,
    String? caption,
    List<Uint8List> photos = const [],
    bool share = false,
    List<String> tags = const [],
  }) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) {
      throw StateError('Sesi tidak valid.');
    }
    final memory = await _ref
        .read(backendProvider)
        .addMemory(
          author: user,
          couple: couple,
          memoryDate: memoryDate,
          title: title,
          caption: caption,
          photos: photos,
          share: share,
          tags: tags,
        );
    if (share) unawaited(_ref.read(uploadQueueProvider)?.drain());
    _refresh();
    return memory;
  }

  Future<void> update({
    required String memoryId,
    required int expectedVersion,
    DateTime? memoryDate,
    String? title,
    String? caption,
    List<Uint8List>? photos,
    bool share = false,
    List<String>? tags,
  }) async {
    final user = _ref.read(sessionProvider).user;
    if (user == null) return;
    await _ref
        .read(backendProvider)
        .updateMemory(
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
    if (share) unawaited(_ref.read(uploadQueueProvider)?.drain());
    _refresh();
  }

  Future<void> delete(String memoryId) async {
    final user = _ref.read(sessionProvider).user;
    if (user == null) return;
    await _ref
        .read(backendProvider)
        .deleteMemory(user: user, memoryId: memoryId);
    _refresh();
  }

  void refresh() => _refresh();
}

final memoriesProvider = StateNotifierProvider<MemoriesNotifier, List<Memory>>((
  ref,
) {
  return MemoriesNotifier(ref);
});

final memoryByIdProvider = Provider.family<Memory?, String>((ref, id) {
  for (final m in ref.watch(memoriesProvider)) {
    if (m.id == id) return m;
  }
  return null;
});
