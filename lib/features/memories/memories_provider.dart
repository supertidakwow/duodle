import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/drawing.dart' show Drawing;
import '../../app/memories.dart' show Album;
import '../../core/session/session_controller.dart';

/// Session-scoped shared album (F08/F09/F10 UI state).
/// In the real backend this maps to media_objects, calendar_events and
/// bucket_items tables (SRS section 5); here it lives in memory and is
/// discarded when the session ends or pairing is revoked.
class AlbumNotifier extends StateNotifier<Album> {
  AlbumNotifier(this._ref) : super(Album()) {
    _watchSession();
  }

  final Ref _ref;

  void _watchSession() {
    _ref.listen(sessionProvider, (previous, next) {
      final wasPaired = previous?.isPaired ?? false;
      if (wasPaired && !next.isPaired) {
        state = Album();
      }
    });
  }
}

final albumProvider =
    StateNotifierProvider<AlbumNotifier, Album>((ref) => AlbumNotifier(ref));

/// Session-scoped doodle gallery (F11).
class DrawingsNotifier extends StateNotifier<List<Drawing>> {
  DrawingsNotifier(this._ref) : super(const []) {
    _watchSession();
  }

  final Ref _ref;

  void _watchSession() {
    _ref.listen(sessionProvider, (previous, next) {
      final wasPaired = previous?.isPaired ?? false;
      if (wasPaired && !next.isPaired) {
        state = const [];
      }
    });
  }

  void add(Drawing drawing) => state = [drawing, ...state];
}

final drawingsProvider =
    StateNotifierProvider<DrawingsNotifier, List<Drawing>>((ref) {
  return DrawingsNotifier(ref);
});
