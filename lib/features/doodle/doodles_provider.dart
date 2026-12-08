import 'package:material_ui/material_ui.dart' show Offset;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';

/// SC-28 gallery filter: Semua / Terkirim (own shared sends) / Pribadi (own).
enum GalleryFilter { all, sent, personal }

/// F11 / FR-19, FR-27: doodle gallery. Private items are visible only to
/// their author; the partner never sees them in any list.
class DoodlesNotifier extends StateNotifier<List<Doodle>> {
  DoodlesNotifier(this._ref) : super(const []) {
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
    final user = session.user;
    if (couple == null || user == null || !session.isPaired) {
      state = const [];
      return;
    }
    state = _ref.read(backendProvider).doodlesOf(couple, user.id);
  }

  /// `mode` decides visibility: private stays with the author, shared goes
  /// to the couple. Nothing else is auto-saved.
  Future<void> save({
    required List<List<Offset>> lines,
    required DoodleMode mode,
  }) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) return;
    await _ref
        .read(backendProvider)
        .saveDoodle(author: user, couple: couple, lines: lines, mode: mode);
    _refresh();
  }

  Future<void> delete(String doodleId) async {
    final user = _ref.read(sessionProvider).user;
    if (user == null) return;
    await _ref.read(backendProvider).deleteDoodle(user: user, doodleId: doodleId);
    _refresh();
  }

  void refresh() => _refresh();
}

final doodlesProvider =
    StateNotifierProvider<DoodlesNotifier, List<Doodle>>((ref) {
      return DoodlesNotifier(ref);
    });

final galleryFilterProvider =
    StateProvider<GalleryFilter>((ref) => GalleryFilter.all);
