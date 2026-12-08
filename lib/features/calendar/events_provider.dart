import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';

/// F09 / FR-16: shared agenda list for the active couple.
class EventsNotifier extends StateNotifier<List<CalendarEvent>> {
  EventsNotifier(this._ref) : super(const []) {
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
    state = _ref.read(backendProvider).eventsOf(couple);
  }

  Future<void> save({
    required String title,
    required DateTime localDate,
    String? note,
    TimeOfDayValue? startTime,
    DateTime? reminderAt,
    String? eventId,
    int? expectedVersion,
  }) async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null) return;
    await _ref.read(backendProvider).upsertEvent(
      author: user,
      couple: couple,
      title: title,
      localDate: localDate,
      note: note,
      startTime: startTime,
      reminderAt: reminderAt,
      eventId: eventId,
      expectedVersion: expectedVersion,
    );
    _refresh();
  }

  Future<void> delete(String eventId) async {
    await _ref.read(backendProvider).deleteEvent(eventId: eventId);
    _refresh();
  }

  void refresh() => _refresh();
}

final eventsProvider =
    StateNotifierProvider<EventsNotifier, List<CalendarEvent>>((ref) {
      return EventsNotifier(ref);
    });

final eventByIdProvider = Provider.family<CalendarEvent?, String>((ref, id) {
  for (final e in ref.watch(eventsProvider)) {
    if (e.id == id) return e;
  }
  return null;
});
