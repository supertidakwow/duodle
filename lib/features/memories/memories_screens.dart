/// v0.3 P1 — F08 Kenangan + F09 Kalender.
///
/// Implements SC-21 (timeline), SC-22A (source sheet), SC-22/SC-23E (memory
/// editor, create + edit), SC-23 (detail), SC-24 (calendar), SC-25/SC-25A
/// (event editor + date-time modal) per SRS §7.6/§7.7 (FR-26, FR-31, NAV-11)
/// and PRD-Design §6/§6.1 rows DS-09, DS-09b, DS-10, DS-10a, DS-11, DS-11b,
/// DS-11c.
///
/// Router wiring (`lib/app/router.dart`):
///  * `/memories`                → [MemoriesScreen] (shell branch root, navbar)
///  * `/memories/calendar`       → [CalendarScreen] (nested branch, navbar)
///  * `/memories/source`         → [MemorySourceSheetRoute] (outside shell)
///  * `/memories/new`            → [AddMemoryScreen] (outside shell)
///  * `/memories/calendar/event` → [EventEditorScreen] (outside shell, `?id=`)
///  * `/memories/:id`            → [MemoryDetailScreen] (wired by the lead)
///
/// Draft / edit stashing (this GoRouter setup gives the editor routes no
/// `extra` and no path parameter, so cross-route draft state uses two small
/// in-file Riverpod stashes — the only mutable state that outlives a route):
///  * [pendingMemoryPhotosProvider] — photo bytes picked by the source sheet
///    (SC-22A/SC-22B → local draft only, never an upload, NAV-11). Consumed
///    once by [AddMemoryScreen] on entry.
///  * [pendingMemoryEditProvider] — memory id stashed by
///    [MemoryDetailScreen]'s "Ubah kenangan" so [AddMemoryScreen] opens in
///    edit (SC-23E) mode. Also consumed once on entry.
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/mock_backend.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/partner_required.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/paper_toggle.dart';
import '../calendar/events_provider.dart';
import 'memories_provider.dart';

// ─── Draft / edit stashes (NAV-11: local drafts, no auto-upload) ────────────

/// Photo bytes staged by the source sheet or the editor's gallery button.
/// [AddMemoryScreen] consumes and clears this on entry; picking alone never
/// uploads or saves anything (FR-26, NAV-11).
final pendingMemoryPhotosProvider = StateProvider<List<Uint8List>>(
  (ref) => const [],
);

/// Memory id for SC-23E: [MemoryDetailScreen] stashes it, then pushes
/// `/memories/new`; [AddMemoryScreen] consumes it and loads the memory from
/// `memoriesProvider` in edit mode.
final pendingMemoryEditProvider = StateProvider<String?>((ref) => null);

/// FR-26: hard cap of 0–10 photos per memory.
const int _maxMemoryPhotos = 10;

// ─── SC-21 · DS-09 — Kenangan / Timeline ────────────────────────────────────

/// DS-09: reverse-chronological timeline of photo + note cards with a
/// Timeline/Kalender filter (NO Bucket List chip — §6.1 DS-09) and a round
/// "+" that opens the source sheet.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memories = ref.watch(memoriesProvider);
    final photoCount = memories.fold<int>(
      0,
      (sum, m) => sum + m.photos.length,
    );
    final noteCount = memories.where((m) => m.photos.isEmpty).length;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kenangan', style: DuodleTheme.h1),
                        const SizedBox(height: DuodleTheme.xs),
                        Text(
                          '$photoCount foto · $noteCount cerita',
                          style: DuodleTheme.caption,
                        ),
                      ],
                    ),
                  ),
                  _RoundAddButton(
                    tooltip: 'Tambah kenangan',
                    onTap: () => context.push('/memories/source'),
                  ),
                ],
              ),
            ),
            // §6.1 DS-09: exactly two options. Kalender is a nested branch
            // route, so the navbar and the Kenangan tab stay visible.
            _SegmentedFilter(
              options: const ['Timeline', 'Kalender'],
              selectedIndex: 0,
              onSelect: (i) {
                if (i == 1) context.push('/memories/calendar');
              },
            ),
            const SizedBox(height: DuodleTheme.m),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async =>
                    ref.read(memoriesProvider.notifier).refresh(),
                child: memories.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        children: [
                          SizedBox(
                            height:
                                MediaQuery.sizeOf(context).height * 0.55,
                            child: EmptyState(
                              title: 'Belum ada kenangan',
                              message:
                                  'Simpan momen kecil — foto atau catatan — '
                                  'supaya kalian bisa mengenangnya lagi.',
                              ctaLabel: 'Tambah kenangan',
                              onCta: () => context.push('/memories/source'),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          DuodleTheme.pageMargin,
                          0,
                          DuodleTheme.pageMargin,
                          104,
                        ),
                        itemCount: memories.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: DuodleTheme.m),
                        itemBuilder: (context, i) {
                          final memory = memories[i];
                          return _MemoryTimelineCard(
                            memory: memory,
                            onTap: () =>
                                context.push('/memories/${memory.id}'),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Timeline card variant: photo card (thumbnail + title/caption + date) or
/// note-only card (vanilla paper + story text). Tap opens SC-23 detail.
class _MemoryTimelineCard extends StatelessWidget {
  const _MemoryTimelineCard({required this.memory, this.onTap});

  final Memory memory;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = memory.title ?? '';
    final caption = memory.caption ?? '';
    final headline = title.isNotEmpty ? title : caption;
    final hasPhoto = memory.photos.isNotEmpty;

    final card = hasPhoto
        ? PaperCard(
            onTap: onTap,
            padding: EdgeInsets.zero,
            semanticLabel: headline.isEmpty
                ? 'Kenangan ${dateLabel(memory.memoryDate)}'
                : headline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (headline.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DuodleTheme.l,
                      DuodleTheme.l,
                      DuodleTheme.l,
                      DuodleTheme.m,
                    ),
                    child: Text(
                      headline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DuodleTheme.script.copyWith(fontSize: 21),
                    ),
                  ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                  child: Image.memory(
                    memory.photos.first,
                    height: 170,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DuodleTheme.l,
                    DuodleTheme.m,
                    DuodleTheme.l,
                    DuodleTheme.m,
                  ),
                  child: Row(
                    children: [
                      const Text('Foto', style: DuodleTheme.caption),
                      const Spacer(),
                      Text(
                        dayMonthLabel(memory.memoryDate),
                        style: DuodleTheme.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : PaperCard(
            variant: PaperCardVariant.note,
            onTap: onTap,
            semanticLabel: headline.isEmpty
                ? 'Catatan ${dateLabel(memory.memoryDate)}'
                : headline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(DuodleTheme.l),
                  decoration: BoxDecoration(
                    color: DuodleTheme.honey,
                    borderRadius: BorderRadius.circular(
                      DuodleTheme.inputRadius,
                    ),
                  ),
                  child: Text(
                    headline.isEmpty ? '· · ·' : headline,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: DuodleTheme.script.copyWith(fontSize: 21),
                  ),
                ),
                const SizedBox(height: DuodleTheme.s),
                Row(
                  children: [
                    const Text('Catatan', style: DuodleTheme.caption),
                    const Spacer(),
                    Text(
                      dayMonthLabel(memory.memoryDate),
                      style: DuodleTheme.caption,
                    ),
                  ],
                ),
              ],
            ),
          );

    // DS-09 shows a small terracotta dot marking each timeline entry.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: DuodleTheme.xl),
          child: _Dot(color: DuodleTheme.primary, size: 8),
        ),
        const SizedBox(width: DuodleTheme.s),
        Expanded(child: card),
      ],
    );
  }
}

// ─── SC-24 · DS-11 — Kalender (nested under the Kenangan branch) ────────────

/// DS-11: month grid with agenda/anniversary/photo markers, a legend, the
/// selected-day agenda below, and a round "+" for the event editor. The
/// Timeline/Kalender filter returns to `/memories` (popOrGo).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  final DateTime _now = DateUtils.dateOnly(DateTime.now());
  late DateTime _month = DateTime(_now.year, _now.month);
  late DateTime _selected = _now;

  static const _weekdayLabels = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final memories = ref.watch(memoriesProvider);
    final events = ref.watch(eventsProvider);
    final relationshipStart = ref
        .watch(sessionProvider)
        .couple
        ?.relationshipStartDate;

    final agendaDays = events
        .map((e) => DateUtils.dateOnly(e.localDate))
        .toSet();
    final photoDays = {
      for (final m in memories)
        if (m.photos.isNotEmpty) DateUtils.dateOnly(m.memoryDate),
    };

    bool hasAgenda(DateTime d) => agendaDays.contains(d);
    bool hasPhoto(DateTime d) => photoDays.contains(d);
    bool isAnniversary(DateTime d) =>
        relationshipStart != null &&
        d.day == relationshipStart.day &&
        !DateTime(d.year, d.month).isBefore(
          DateTime(relationshipStart.year, relationshipStart.month),
        );

    final dayEvents = events
        .where((e) => _sameDay(e.localDate, _selected))
        .toList();
    final dayPhotos = memories
        .where((m) => m.photos.isNotEmpty && _sameDay(m.memoryDate, _selected))
        .toList();
    final anniversaryMonths = isAnniversary(_selected) &&
            relationshipStart != null
        ? (_selected.year - relationshipStart.year) * 12 +
              (_selected.month - relationshipStart.month)
        : null;

    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = _month.weekday - 1; // Monday-first grid (hari mulai=0).
    final weeks = ((leading + daysInMonth) / 7).ceil();

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Month header: ‹ Desember 2025 › + round "+" → event editor.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.s,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Bulan sebelumnya',
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(
                      Icons.chevron_left,
                      color: DuodleTheme.ink,
                      size: 28,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy', 'id').format(_month),
                      textAlign: TextAlign.center,
                      style: DuodleTheme.script.copyWith(fontSize: 26),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bulan berikutnya',
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(
                      Icons.chevron_right,
                      color: DuodleTheme.ink,
                      size: 28,
                    ),
                  ),
                  _RoundAddButton(
                    tooltip: 'Tambah agenda',
                    onTap: () => context.push('/memories/calendar/event'),
                  ),
                ],
              ),
            ),
            // §6.1 DS-11: no Bucket List chip; Timeline returns to SC-21.
            _SegmentedFilter(
              options: const ['Timeline', 'Kalender'],
              selectedIndex: 1,
              onSelect: (i) {
                if (i == 0) popOrGo(context, '/memories');
              },
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.read(eventsProvider.notifier).refresh();
                  ref.read(memoriesProvider.notifier).refresh();
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    DuodleTheme.pageMargin,
                    DuodleTheme.s,
                    DuodleTheme.pageMargin,
                    104,
                  ),
                  children: [
                    PaperCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DuodleTheme.s,
                        vertical: DuodleTheme.m,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              for (final label in _weekdayLabels)
                                Expanded(
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: DuodleTheme.sectionLabel,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: DuodleTheme.xs),
                          for (var w = 0; w < weeks; w++)
                            Row(
                              children: [
                                for (var c = 0; c < 7; c++)
                                  Expanded(
                                    child: _dayCell(
                                      _cellDate(w, c, leading),
                                      hasAgenda: (d) => hasAgenda(d),
                                      hasPhoto: (d) => hasPhoto(d),
                                      isAnniversary: (d) => isAnniversary(d),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    // Informatif legend only — the dots mark the grid, they
                    // are not routes (FR-31: no fake routes).
                    Wrap(
                      spacing: DuodleTheme.l,
                      runSpacing: DuodleTheme.xs,
                      children: [
                        const _LegendItem(
                          color: DuodleTheme.honey,
                          label: 'Agenda',
                        ),
                        const _LegendItem(
                          color: DuodleTheme.primary,
                          label: 'Anniversary',
                        ),
                        const _LegendItem(
                          color: DuodleTheme.olive,
                          label: 'Foto',
                        ),
                      ],
                    ),
                    const SizedBox(height: DuodleTheme.l),
                    Text(
                      DateFormat('EEEE, d MMMM', 'id').format(_selected),
                      style: DuodleTheme.h2,
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    if (anniversaryMonths != null)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: DuodleTheme.m,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(DuodleTheme.l),
                          decoration: BoxDecoration(
                            color: DuodleTheme.vanilla,
                            borderRadius: BorderRadius.circular(
                              DuodleTheme.cardRadius,
                            ),
                            border: Border.all(
                              color: DuodleTheme.outlineDecorative,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.favorite,
                                size: 18,
                                color: DuodleTheme.primary,
                              ),
                              const SizedBox(width: DuodleTheme.s),
                              Expanded(
                                child: Text(
                                  anniversaryMonths == 0
                                      ? 'Hari pertama kalian'
                                      : 'Hari pertama kalian · '
                                            '$anniversaryMonths bulan bersama',
                                  style: DuodleTheme.listTitle.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (dayEvents.isEmpty &&
                        dayPhotos.isEmpty &&
                        anniversaryMonths == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: DuodleTheme.l,
                        ),
                        child: Text(
                          'Belum ada agenda di hari ini. '
                          'Rencana kecil pun berharga — tekan + di atas.',
                          style: DuodleTheme.body.copyWith(
                            color: DuodleTheme.inkMuted,
                          ),
                        ),
                      ),
                    for (final event in dayEvents)
                      Padding(
                        padding: const EdgeInsets.only(bottom: DuodleTheme.m),
                        child: PaperCard(
                          onTap: () => context.push(
                            '/memories/calendar/event'
                            '?id=${Uri.encodeComponent(event.id)}',
                          ),
                          semanticLabel: 'Ubah agenda ${event.title}',
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      event.title,
                                      style: DuodleTheme.listTitle.copyWith(
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: DuodleTheme.xs),
                                    Text(
                                      event.allDay
                                          ? 'Sepanjang hari'
                                          : _timeLabel(event.startTime),
                                      style: DuodleTheme.listSubtitle,
                                    ),
                                    if ((event.note ?? '').isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        event.note!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: DuodleTheme.listSubtitle,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: DuodleTheme.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final memory in dayPhotos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: DuodleTheme.m),
                        child: PaperCard(
                          onTap: () =>
                              context.push('/memories/${memory.id}'),
                          semanticLabel: 'Lihat kenangan',
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  DuodleTheme.inputRadius,
                                ),
                                child: Image.memory(
                                  memory.photos.first,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                              const SizedBox(width: DuodleTheme.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (memory.title ?? '').isNotEmpty
                                          ? memory.title!
                                          : (memory.caption ?? 'Kenangan'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          DuodleTheme.listTitle.copyWith(
                                            fontSize: 15,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Kenangan hari ini',
                                      style: DuodleTheme.listSubtitle,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: DuodleTheme.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime? _cellDate(int week, int col, int leading) {
    final index = week * 7 + col - leading + 1;
    if (index < 1 || index > DateTime(_month.year, _month.month + 1, 0).day) {
      return null;
    }
    return DateTime(_month.year, _month.month, index);
  }

  Widget _dayCell(
    DateTime? day, {
    required bool Function(DateTime) hasAgenda,
    required bool Function(DateTime) hasPhoto,
    required bool Function(DateTime) isAnniversary,
  }) {
    if (day == null) return const SizedBox(height: 58);
    final selected = _sameDay(day, _selected);
    final isToday = _sameDay(day, _now);
    final markers = <Color>[
      if (hasAgenda(day)) DuodleTheme.honey,
      if (isAnniversary(day)) DuodleTheme.primary,
      if (hasPhoto(day)) DuodleTheme.olive,
    ];
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${dateLabel(day)}'
          '${markers.isEmpty ? '' : ', ada penanda'}',
      child: InkWell(
        onTap: () => setState(() => _selected = day),
        customBorder: const CircleBorder(),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? DuodleTheme.primary : null,
                  border: isToday && !selected
                      ? Border.all(color: DuodleTheme.outline, width: 1.5)
                      : null,
                ),
                child: Text(
                  '${day.day}',
                  style: DuodleTheme.title.copyWith(
                    fontSize: 16,
                    color: selected
                        ? DuodleTheme.onPrimary
                        : DuodleTheme.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final color in markers)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: _Dot(color: color, size: 5),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── SC-22A · DS-10a — Pilih sumber ─────────────────────────────────────────

/// DS-10a: a bottom-sheet-styled card over a scrim (route lives outside the
/// shell, so the sheet is painted here rather than via showModalBottomSheet).
/// Kamera/Galeri produce a LOCAL draft only (NAV-11): the bytes go into
/// [pendingMemoryPhotosProvider] and the editor replaces this route, so
/// back from the editor returns to Kenangan, not a stale sheet. Cancel keeps
/// everything untouched.
class MemorySourceSheetRoute extends ConsumerStatefulWidget {
  const MemorySourceSheetRoute({super.key});

  @override
  ConsumerState<MemorySourceSheetRoute> createState() =>
      _MemorySourceSheetRouteState();
}

class _MemorySourceSheetRouteState
    extends ConsumerState<MemorySourceSheetRoute> {
  bool _busy = false;
  String? _message;

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final (bytes, error) = await _pickPhotoBytes(source);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      // Permission denied / picker failure: friendly notice, stay on sheet.
      setState(() => _message = error);
      return;
    }
    if (bytes == null) return; // Cancelled — nothing changes.
    final current = ref.read(pendingMemoryPhotosProvider);
    if (current.length >= _maxMemoryPhotos) {
      // FR-26 cap, stated clearly instead of silently dropping the photo.
      setState(() => _message = 'Maksimal 10 foto per kenangan.');
      return;
    }
    ref.read(pendingMemoryPhotosProvider.notifier).state = [
      ...current,
      bytes,
    ];
    if (mounted) context.pushReplacement('/memories/new');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (session.user == null || session.couple == null || !session.isPaired) {
      return const PartnerRequiredScreen();
    }
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: Stack(
        children: [
          // Non-interactive scrim: tapping it closes the sheet (cancel).
          Positioned.fill(
            child: GestureDetector(
              onTap: () => popOrGo(context, '/memories'),
              child: ColoredBox(
                color: DuodleTheme.ink.withValues(alpha: 0.35),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: DuodleTheme.surface,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(DuodleTheme.xxl),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: DuodleTheme.outlineDecorative,
                      width: 1.5,
                    ),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.m,
                  DuodleTheme.pageMargin,
                  DuodleTheme.l,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: DuodleTheme.outlineDecorative,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tambah kenangan',
                            style: DuodleTheme.script.copyWith(fontSize: 26),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => popOrGo(context, '/memories'),
                          icon: const Icon(
                            Icons.cancel_outlined,
                            color: DuodleTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      'Pilih dari mana fotonya datang.',
                      style: DuodleTheme.body.copyWith(
                        color: DuodleTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.l),
                    _SourceOption(
                      icon: Icons.photo_camera_outlined,
                      title: 'Kamera',
                      subtitle:
                          'Ambil foto sekarang, langsung masuk kenangan.',
                      selected: true,
                      onTap: _busy ? null : () => _pick(ImageSource.camera),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    _SourceOption(
                      icon: Icons.photo_library_outlined,
                      title: 'Galeri',
                      subtitle:
                          'Pilih sampai 10 foto lewat Android Photo Picker.',
                      onTap: _busy ? null : () => _pick(ImageSource.gallery),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    _SourceOption(
                      icon: Icons.menu_book_outlined,
                      title: 'Catatan saja',
                      subtitle: 'Tulis cerita tanpa foto.',
                      onTap: _busy
                          ? null
                          : () => context.pushReplacement('/memories/new'),
                    ),
                    if (_busy) ...[
                      const SizedBox(height: DuodleTheme.m),
                      Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: DuodleTheme.primary,
                            ),
                          ),
                          const SizedBox(width: DuodleTheme.s),
                          Text(
                            'Menyiapkan pemilih foto…',
                            style: DuodleTheme.caption,
                          ),
                        ],
                      ),
                    ],
                    if (_message != null) ...[
                      const SizedBox(height: DuodleTheme.m),
                      Text(
                        _message!,
                        style: const TextStyle(
                          color: DuodleTheme.error,
                          fontFamily: DuodleTheme.fontBody,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: DuodleTheme.l),
                    Text(
                      'Duodle hanya menerima foto yang kalian pilih. '
                      'Galeri tidak dibaca, dan foto baru tersimpan setelah '
                      'kalian menekan Simpan.',
                      style: DuodleTheme.listSubtitle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? DuodleTheme.blush : DuodleTheme.surface,
      borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: DuodleTheme.minTouchTarget,
          ),
          padding: const EdgeInsets.all(DuodleTheme.m),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
            border: Border.all(
              color: selected
                  ? DuodleTheme.primary
                  : DuodleTheme.outlineDecorative,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? DuodleTheme.primary : DuodleTheme.vanilla,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? DuodleTheme.onPrimary
                      : DuodleTheme.primary,
                ),
              ),
              const SizedBox(width: DuodleTheme.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: DuodleTheme.listTitle),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: DuodleTheme.listSubtitle.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: DuodleTheme.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── SC-22 / SC-23E · DS-10 — Tambah / Ubah kenangan ────────────────────────

/// DS-10: Judul (opsional, ≤80), Tanggal (default hari ini), cerita ≤2000,
/// foto 0–10. FR-26: a note-only memory (0 foto) saves as long as judul or
/// cerita is filled — a photo is NOT required. Edit mode (SC-23E) is entered
/// via [pendingMemoryEditProvider]; picked photos arrive via
/// [pendingMemoryPhotosProvider]. No navbar (route sits outside the shell).
class AddMemoryScreen extends ConsumerStatefulWidget {
  const AddMemoryScreen({super.key});

  @override
  ConsumerState<AddMemoryScreen> createState() => _AddMemoryScreenState();
}

class _AddMemoryScreenState extends ConsumerState<AddMemoryScreen> {
  final _title = TextEditingController();
  final _story = TextEditingController();

  DateTime _date = DateUtils.dateOnly(DateTime.now());
  List<Uint8List> _photos = [];

  String? _editingId;
  int _version = 0;

  bool _dirty = false;
  bool _allowPop = false;
  bool _saving = false;
  bool _picking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Consume the cross-route stashes. Reads are safe here; the provider
    // writes that clear them are deferred to a post-frame callback because
    // Riverpod forbids mutations while the widget tree is building.
    final pendingPhotos = ref.read(pendingMemoryPhotosProvider);
    if (pendingPhotos.isNotEmpty) {
      _photos = List.of(pendingPhotos);
      _dirty = true;
    }
    final editId = ref.read(pendingMemoryEditProvider);
    if (editId != null) {
      final memory = ref
          .read(memoriesProvider)
          .where((m) => m.id == editId)
          .firstOrNull;
      if (memory != null) {
        _editingId = memory.id;
        _version = memory.version;
        _date = DateUtils.dateOnly(memory.memoryDate);
        _title.text = memory.title ?? '';
        _story.text = memory.caption ?? '';
        _photos = List.of(memory.photos);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(pendingMemoryPhotosProvider.notifier).state = const [];
      ref.read(pendingMemoryEditProvider.notifier).state = null;
    });
    _title.addListener(_markDirty);
    _story.addListener(_markDirty);
  }

  @override
  void dispose() {
    _title.removeListener(_markDirty);
    _story.removeListener(_markDirty);
    _title.dispose();
    _story.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _pickMorePhotos(ImageSource source) async {
    if (_photos.length >= _maxMemoryPhotos) {
      setState(() => _error = 'Maksimal 10 foto per kenangan.');
      return;
    }
    setState(() {
      _picking = true;
      _error = null;
    });
    final (bytes, error) = await _pickPhotoBytes(source);
    if (!mounted) return;
    setState(() => _picking = false);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (bytes == null) return; // Cancelled — draft untouched.
    setState(() {
      _photos = [..._photos, bytes];
      _dirty = true;
    });
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
      helpText: 'Kapan kenangan ini terjadi?',
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateUtils.dateOnly(picked);
        _dirty = true;
      });
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final story = _story.text.trim();
    // FR-26 client mirror of the backend rule: note-only needs text/title.
    if (_photos.isEmpty && title.isEmpty && story.isEmpty) {
      setState(
        () => _error =
            'Kenangan tanpa foto perlu berisi catatan atau judul.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final notifier = ref.read(memoriesProvider.notifier);
    try {
      final id = _editingId;
      if (id == null) {
        await notifier.add(
          memoryDate: _date,
          title: title.isEmpty ? null : title,
          caption: story.isEmpty ? null : story,
          photos: _photos,
        );
      } else {
        // Trimmed strings (possibly empty) so clearing a field actually
        // clears it; tags are preserved by passing null.
        await notifier.update(
          memoryId: id,
          expectedVersion: _version,
          memoryDate: _date,
          title: title,
          caption: story,
          photos: _photos,
        );
      }
      if (!mounted) return;
      _finish('/memories');
    } on ConflictException catch (e) {
      if (!mounted) return;
      // NAV-07: 409 → inline error + reload, keep the draft.
      notifier.refresh();
      final fresh = ref
          .read(memoriesProvider)
          .where((m) => m.id == _editingId)
          .firstOrNull;
      setState(() {
        _saving = false;
        if (fresh != null) _version = fresh.version;
        _error = '${e.message} Draft-mu tetap di sini, coba simpan lagi.';
      });
    } on ValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Kenangan belum tersimpan. Cek koneksi lalu coba lagi.';
      });
    }
  }

  void _finish(String fallback) {
    setState(() {
      _saving = false;
      _dirty = false;
      _allowPop = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) popOrGo(context, fallback);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Both people own a memory: gate the editor while unpaired.
    final session = ref.watch(sessionProvider);
    if (session.user == null || session.couple == null || !session.isPaired) {
      return const PartnerRequiredScreen();
    }
    final editing = _editingId != null;
    return PopScope(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard(
          context,
          title: 'Buang kenangan?',
          message: editing
              ? 'Perubahan pada kenangan ini belum tersimpan.'
              : 'Kenangan yang kamu tulis belum tersimpan.',
        );
        if (!discard || !mounted) return;
        _finish('/memories');
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          leading: IconButton(
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: DuodleTheme.ink),
          ),
          title: Text(
            editing ? 'Ubah kenangan' : 'Tambah kenangan',
            style: DuodleTheme.script.copyWith(fontSize: 24),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              DuodleTheme.s,
              DuodleTheme.pageMargin,
              DuodleTheme.m,
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: (_saving || _picking) ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: DuodleTheme.primary,
                    foregroundColor: DuodleTheme.onPrimary,
                    minimumSize: const Size(
                      0,
                      DuodleTheme.minTouchTarget,
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: DuodleTheme.onPrimary,
                          ),
                        )
                      : Text(editing ? 'Simpan perubahan' : 'Simpan kenangan'),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              DuodleTheme.s,
              DuodleTheme.pageMargin,
              DuodleTheme.l,
            ),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('FOTO', style: DuodleTheme.sectionLabel),
                  ),
                  Text(
                    '${_photos.length} dipilih · maks $_maxMemoryPhotos',
                    style: DuodleTheme.caption,
                  ),
                ],
              ),
              const SizedBox(height: DuodleTheme.s),
              if (_photos.isEmpty)
                Container(
                  height: 160,
                  decoration: BoxDecoration(
                    color: DuodleTheme.vanilla,
                    borderRadius: BorderRadius.circular(
                      DuodleTheme.cardRadius,
                    ),
                    border: Border.all(color: DuodleTheme.line),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 40,
                        color: DuodleTheme.inkMuted,
                      ),
                      const SizedBox(height: DuodleTheme.s),
                      Text(
                        'Tanpa foto juga boleh — cukup tulis ceritanya.',
                        style: DuodleTheme.caption,
                      ),
                    ],
                  ),
                )
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                  child: Image.memory(
                    _photos.first,
                    height: 210,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              const SizedBox(height: DuodleTheme.m),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length + 1,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: DuodleTheme.s),
                  itemBuilder: (context, i) {
                    if (i == _photos.length) {
                      return Semantics(
                        button: true,
                        label: 'Tambah foto',
                        child: InkWell(
                          onTap: _picking
                              ? null
                              : () => _pickMorePhotos(ImageSource.gallery),
                          borderRadius: BorderRadius.circular(
                            DuodleTheme.inputRadius,
                          ),
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: DuodleTheme.vanilla,
                              borderRadius: BorderRadius.circular(
                                DuodleTheme.inputRadius,
                              ),
                              border: Border.all(color: DuodleTheme.line),
                            ),
                            child: _picking
                                ? const Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: DuodleTheme.primary,
                                      ),
                                    ),
                                  )
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add,
                                        size: 22,
                                        color: DuodleTheme.primary,
                                      ),
                                      Text(
                                        'Foto',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: DuodleTheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      );
                    }
                    return Semantics(
                      button: true,
                      label: 'Hapus foto ${i + 1}',
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _photos = [..._photos]..removeAt(i);
                            _dirty = true;
                            _error = null;
                          });
                        },
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.inputRadius,
                        ),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                DuodleTheme.inputRadius,
                              ),
                              child: Image.memory(
                                _photos[i],
                                width: 80,
                                height: 80,
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                            Positioned(
                              right: 2,
                              top: 2,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: DuodleTheme.ink,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 12,
                                  color: DuodleTheme.onPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: DuodleTheme.xs),
              Text(
                'Ketuk foto untuk melepasnya. Foto hanya tersimpan setelah '
                'kalian menekan Simpan.',
                style: DuodleTheme.listSubtitle,
              ),
              const SizedBox(height: DuodleTheme.l),
              TextField(
                controller: _title,
                maxLength: 80,
                textInputAction: TextInputAction.next,
                style: DuodleTheme.body,
                decoration: const InputDecoration(
                  labelText: 'Judul (opsional)',
                  counterText: '',
                  hintText: 'Jalan pagi di hari Minggu',
                ),
              ),
              const SizedBox(height: DuodleTheme.m),
              InkWell(
                onTap: _chooseDate,
                borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: DuodleTheme.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DuodleTheme.l,
                  ),
                  decoration: BoxDecoration(
                    color: DuodleTheme.surface,
                    borderRadius: BorderRadius.circular(
                      DuodleTheme.inputRadius,
                    ),
                    border: Border.all(color: DuodleTheme.outlineDecorative),
                  ),
                  child: Row(
                    children: [
                      const Text('Tanggal', style: DuodleTheme.body),
                      const Spacer(),
                      Text(
                        dateLabel(_date),
                        style: DuodleTheme.listTitle.copyWith(fontSize: 14),
                      ),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: DuodleTheme.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: DuodleTheme.m),
              TextField(
                controller: _story,
                minLines: 4,
                maxLines: null,
                maxLength: 2000,
                style: DuodleTheme.body.copyWith(height: 1.5),
                decoration: const InputDecoration(
                  labelText: 'Catatan / cerita',
                  counterText: '',
                  hintText:
                      'Ceritakan momennya — apa yang terjadi, apa yang '
                      'kalian rasakan…',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: DuodleTheme.s),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: DuodleTheme.error,
                    fontFamily: DuodleTheme.fontBody,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── SC-23 · DS-09b — Detail kenangan ───────────────────────────────────────

/// DS-09b: main photo (swipeable when several) + thumbnails, display title,
/// story, date, tags, author line. Overflow ⋮ appears ONLY for the author
/// ("Ubah kenangan" / "Hapus kenangan" — no duplicated inline buttons).
/// No navbar; Back → popOrGo('/memories').
class MemoryDetailScreen extends ConsumerStatefulWidget {
  const MemoryDetailScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  ConsumerState<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends ConsumerState<MemoryDetailScreen> {
  final PageController _pager = PageController();

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Hapus kenangan?',
      message:
          'Kenangan ini hilang dari ruang kalian dan tidak bisa '
          'dikembalikan.',
      confirmLabel: 'Hapus kenangan',
      variant: ConfirmationVariant.destructive,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(memoriesProvider.notifier).delete(widget.memoryId);
    } on ForbiddenException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      return;
    }
    if (context.mounted) popOrGo(context, '/memories');
  }

  @override
  Widget build(BuildContext context) {
    final memory = ref.watch(memoryByIdProvider(widget.memoryId));
    final userId = ref.watch(sessionProvider).user?.id;

    if (memory == null) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: () => popOrGo(context, '/memories'),
            icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
          ),
          title: const Text('Kenangan'),
        ),
        body: const EmptyState(
          title: 'Kenangan tidak ditemukan',
          message: 'Mungkin kenangan ini sudah dihapus oleh pembuatnya.',
        ),
      );
    }

    final isAuthor = memory.authorId == userId;
    final photos = memory.photos;
    final title = memory.title ?? '';
    final story = memory.caption ?? '';
    final authorLabel = isAuthor ? 'Kamu' : memory.authorName;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/memories'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Kenangan'),
        actions: [
          // §6.1 DS-09b: overflow only for the author; no duplicate edit/
          // delete controls elsewhere.
          if (isAuthor)
            PopupMenuButton<String>(
              tooltip: 'Menu kenangan',
              icon: const Icon(Icons.more_vert, color: DuodleTheme.ink),
              onSelected: (action) {
                switch (action) {
                  case 'edit':
                    // SC-23E: stash the id, reuse the editor via /memories/new.
                    ref
                        .read(pendingMemoryEditProvider.notifier)
                        .state = memory.id;
                    context.push('/memories/new');
                  case 'delete':
                    _delete(context, ref);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Ubah kenangan')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Hapus kenangan',
                    style: TextStyle(color: DuodleTheme.error),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            0,
            DuodleTheme.pageMargin,
            DuodleTheme.xl,
          ),
          children: [
            if (photos.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                child: SizedBox(
                  height: 300,
                  child: PageView.builder(
                    controller: _pager,
                    itemCount: photos.length,
                    itemBuilder: (context, i) => Image.memory(
                      photos[i],
                      fit: BoxFit.cover,
                      width: double.infinity,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
              if (photos.length > 1) ...[
                const SizedBox(height: DuodleTheme.s),
                SizedBox(
                  height: 56,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: DuodleTheme.s),
                    itemBuilder: (context, i) {
                      final current = _pager.hasClients &&
                          (_pager.page ?? 0).round() == i;
                      return Semantics(
                        button: true,
                        label: 'Lihat foto ${i + 1}',
                        child: InkWell(
                          onTap: () {
                            _pager.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOut,
                            );
                            setState(() {});
                          },
                          borderRadius: BorderRadius.circular(
                            DuodleTheme.inputRadius,
                          ),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                DuodleTheme.inputRadius,
                              ),
                              border: Border.all(
                                color: current
                                    ? DuodleTheme.primary
                                    : DuodleTheme.outlineDecorative,
                                width: current ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                DuodleTheme.inputRadius - 2,
                              ),
                              child: Image.memory(
                                photos[i],
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
            const SizedBox(height: DuodleTheme.l),
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isAuthor
                        ? DuodleTheme.peach
                        : DuodleTheme.olive,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    authorLabel.isEmpty
                        ? '?'
                        : authorLabel.characters.first.toUpperCase(),
                    style: DuodleTheme.listTitle.copyWith(fontSize: 13),
                  ),
                ),
                const SizedBox(width: DuodleTheme.s),
                Expanded(
                  child: Text(
                    '$authorLabel · ${dateLabel(memory.memoryDate)}',
                    style: DuodleTheme.caption,
                  ),
                ),
              ],
            ),
            if (title.isNotEmpty) ...[
              const SizedBox(height: DuodleTheme.m),
              Text(
                title,
                style: DuodleTheme.script.copyWith(
                  fontSize: 30,
                  height: 1.15,
                ),
              ),
            ],
            if (story.isNotEmpty) ...[
              const SizedBox(height: DuodleTheme.m),
              SelectableText(
                story,
                style: DuodleTheme.body.copyWith(height: 1.7),
              ),
            ],
            if (memory.tags.isNotEmpty) ...[
              const SizedBox(height: DuodleTheme.l),
              Wrap(
                spacing: DuodleTheme.s,
                runSpacing: DuodleTheme.xs,
                children: [
                  for (final tag in memory.tags)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DuodleTheme.m,
                        vertical: DuodleTheme.xs,
                      ),
                      decoration: BoxDecoration(
                        color: DuodleTheme.vanilla,
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.chipRadius,
                        ),
                        border: Border.all(
                          color: DuodleTheme.outlineDecorative,
                        ),
                      ),
                      child: Text(tag, style: DuodleTheme.listSubtitle),
                    ),
                ],
              ),
            ],
            if (photos.isEmpty && story.isEmpty && title.isEmpty)
              Text(
                'Kenangan tanpa isi — coba tambahkan cerita lewat menu.',
                style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── SC-25 / SC-25A · DS-11b + DS-11c — Agenda ──────────────────────────────

/// DS-11b: agenda editor. Judul (wajib), catatan, "Tanggal & waktu" opens the
/// SC-25A modal (Pilih fills the draft WITHOUT saving, Batal mutates nothing
/// — NAV-11), "Pengulangan" shows "Sekali saja" only (FR-31 rename, no
/// recurrence control), "Ingatkan saya" switch (reminder at 09.00 on the day,
/// per-user), edit mode offers "Hapus agenda". 409 → inline error + reload.
/// No navbar.
class EventEditorScreen extends ConsumerStatefulWidget {
  const EventEditorScreen({super.key, this.eventId});

  /// When non-null the editor loads this agenda item (edit mode). The router
  /// passes it from the `id` query parameter.
  final String? eventId;

  @override
  ConsumerState<EventEditorScreen> createState() => _EventEditorScreenState();
}

class _EventEditorScreenState extends ConsumerState<EventEditorScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();

  DateTime _date = DateUtils.dateOnly(DateTime.now());
  TimeOfDayValue? _time;
  bool _allDay = true;
  bool _remind = false;

  int? _version;
  bool _loaded = false;
  bool _dirty = false;
  bool _allowPop = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final id = widget.eventId;
    if (id != null) {
      final event = ref
          .read(eventsProvider)
          .where((e) => e.id == id)
          .firstOrNull;
      if (event != null) {
        _loaded = true;
        _version = event.version;
        _date = DateUtils.dateOnly(event.localDate);
        _title.text = event.title;
        _note.text = event.note ?? '';
        _allDay = event.allDay || event.startTime == null;
        _time = _allDay ? null : event.startTime;
        _remind = event.reminderAt != null;
      }
    } else {
      _loaded = true;
    }
    _title.addListener(_markDirty);
    _note.addListener(_markDirty);
  }

  @override
  void dispose() {
    _title.removeListener(_markDirty);
    _note.removeListener(_markDirty);
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _openDateTimeModal() async {
    final draft = await showDialog<_DateTimeDraft>(
      context: context,
      builder: (_) => _DateTimeModal(
        initialDate: _date,
        initialTime: _time,
        initialAllDay: _allDay,
      ),
    );
    // Batal returns null and mutates nothing (SC-25A / NAV-11).
    if (draft == null || !mounted) return;
    setState(() {
      _date = draft.date;
      _time = draft.time;
      _allDay = draft.time == null;
      _dirty = true;
      _error = null;
    });
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Judul agenda wajib diisi ya.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final notifier = ref.read(eventsProvider.notifier);
    try {
      await notifier.save(
        title: title,
        localDate: _date,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        startTime: _allDay ? null : _time,
        // Simple per-user reminder: same day 09.00 (FR-31: reminder per-user).
        reminderAt: _remind ? DateTime(_date.year, _date.month, _date.day, 9) : null,
        eventId: widget.eventId,
        expectedVersion: _version,
      );
      if (!mounted) return;
      _finish();
    } on ConflictException catch (e) {
      if (!mounted) return;
      // NAV-07: 409 → inline error + reload; keep the typed draft.
      notifier.refresh();
      final fresh = ref
          .read(eventsProvider)
          .where((e) => e.id == widget.eventId)
          .firstOrNull;
      setState(() {
        _saving = false;
        if (fresh != null) _version = fresh.version;
        _error = '${e.message} Isi formulirmu dipertahankan — coba simpan '
            'lagi.';
      });
    } on ValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Agenda belum tersimpan. Coba lagi ya.';
      });
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Hapus agenda?',
      message: 'Agenda ini hilang dari kalender kalian berdua.',
      confirmLabel: 'Hapus agenda',
      variant: ConfirmationVariant.destructive,
    );
    if (!confirmed || !mounted) return;
    await ref.read(eventsProvider.notifier).delete(widget.eventId!);
    if (!mounted) return;
    _finish();
  }

  void _finish() {
    setState(() {
      _saving = false;
      _dirty = false;
      _allowPop = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) popOrGo(context, '/memories/calendar');
    });
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.eventId != null;

    if (editing && !_loaded) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          title: const Text('Ubah acara'),
        ),
        body: EmptyState(
          title: 'Agenda tidak ditemukan',
          message: 'Mungkin agenda ini sudah dihapus.',
          ctaLabel: 'Kembali ke kalender',
          onCta: () => popOrGo(context, '/memories/calendar'),
        ),
      );
    }

    final dateTimeLabel =
        '${dayMonthLabel(_date)} · ${_allDay ? 'sepanjang hari' : _timeLabel(_time)}';

    return PopScope(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard(
          context,
          title: 'Buang agenda?',
          message: 'Perubahan pada agenda ini belum tersimpan.',
        );
        if (!discard || !mounted) return;
        _finish();
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          leading: IconButton(
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: DuodleTheme.ink),
          ),
          title: Text(
            editing ? 'Ubah acara' : 'Tambah acara',
            style: DuodleTheme.script.copyWith(fontSize: 24),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              DuodleTheme.s,
              DuodleTheme.pageMargin,
              DuodleTheme.m,
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: DuodleTheme.s),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: DuodleTheme.primary,
                      foregroundColor: DuodleTheme.onPrimary,
                      minimumSize: const Size(
                        0,
                        DuodleTheme.minTouchTarget,
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: DuodleTheme.onPrimary,
                            ),
                          )
                        : const Text('Simpan acara'),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              DuodleTheme.s,
              DuodleTheme.pageMargin,
              DuodleTheme.l,
            ),
            children: [
              TextField(
                controller: _title,
                maxLength: 120,
                textInputAction: TextInputAction.next,
                style: DuodleTheme.body,
                decoration: const InputDecoration(
                  labelText: 'Judul acara',
                  counterText: '',
                  hintText: 'Nonton jazz bareng',
                ),
              ),
              const SizedBox(height: DuodleTheme.m),
              TextField(
                controller: _note,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                style: DuodleTheme.body.copyWith(height: 1.5),
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  counterText: '',
                  hintText: 'Raka sudah pesan tiket',
                ),
              ),
              const SizedBox(height: DuodleTheme.l),
              const Text('Tanggal & waktu', style: DuodleTheme.sectionLabel),
              const SizedBox(height: DuodleTheme.xs),
              InkWell(
                onTap: _openDateTimeModal,
                borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: DuodleTheme.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DuodleTheme.l,
                  ),
                  decoration: BoxDecoration(
                    color: DuodleTheme.surface,
                    borderRadius: BorderRadius.circular(
                      DuodleTheme.inputRadius,
                    ),
                    border: Border.all(color: DuodleTheme.outlineDecorative),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_outlined,
                        size: 18,
                        color: DuodleTheme.primary,
                      ),
                      const SizedBox(width: DuodleTheme.s),
                      Expanded(
                        child: Text(
                          dateTimeLabel,
                          style: DuodleTheme.listTitle.copyWith(
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: DuodleTheme.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: DuodleTheme.l),
              // FR-31 / §6.1 DS-11b: label renamed “Pribadi” → “Pengulangan”,
              // value is display-only — v1.0 has no recurrence besides
              // “Sekali saja”, so this is a state, not a dead control.
              Row(
                children: [
                  const Text(
                    'Pengulangan',
                    style: DuodleTheme.sectionLabel,
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DuodleTheme.m,
                      vertical: DuodleTheme.xs,
                    ),
                    decoration: BoxDecoration(
                      color: DuodleTheme.vanilla,
                      borderRadius: BorderRadius.circular(
                        DuodleTheme.chipRadius,
                      ),
                      border: Border.all(
                        color: DuodleTheme.outlineDecorative,
                      ),
                    ),
                    child: const Text(
                      'Sekali saja',
                      style: DuodleTheme.listSubtitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DuodleTheme.l),
              Container(
                constraints: const BoxConstraints(
                  minHeight: DuodleTheme.minTouchTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: DuodleTheme.l,
                  vertical: DuodleTheme.s,
                ),
                decoration: BoxDecoration(
                  color: DuodleTheme.surface,
                  borderRadius: BorderRadius.circular(
                    DuodleTheme.inputRadius,
                  ),
                  border: Border.all(color: DuodleTheme.outlineDecorative),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ingatkan saya',
                            style: DuodleTheme.listTitle,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pengingat untukmu saja, jam 09.00 di hari-H.',
                            style: DuodleTheme.listSubtitle,
                          ),
                        ],
                      ),
                    ),
                    PaperToggle(
                      value: _remind,
                      onChanged: (v) => setState(() {
                        _remind = v;
                        _dirty = true;
                      }),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: DuodleTheme.s),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: DuodleTheme.error,
                    fontFamily: DuodleTheme.fontBody,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
              if (editing) ...[
                const SizedBox(height: DuodleTheme.l),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _saving ? null : _delete,
                    style: TextButton.styleFrom(
                      foregroundColor: DuodleTheme.error,
                      minimumSize: const Size(
                        0,
                        DuodleTheme.minTouchTarget,
                      ),
                    ),
                    child: const Text('Hapus agenda'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// SC-25A draft result: a date and an optional free time (null = all-day).
class _DateTimeDraft {
  const _DateTimeDraft({required this.date, this.time});
  final DateTime date;
  final TimeOfDayValue? time;
}

/// DS-11c: date + time modal. Quick chips "Hari ini"/"Besok", free date via
/// showDatePicker, free time via showTimePicker ("Jam bebas"), and a
/// "Sepanjang hari" switch that clears the time. Pilih writes the draft back
/// to the editor WITHOUT saving; Batal mutates nothing (NAV-11).
class _DateTimeModal extends StatefulWidget {
  const _DateTimeModal({
    required this.initialDate,
    required this.initialTime,
    required this.initialAllDay,
  });

  final DateTime initialDate;
  final TimeOfDayValue? initialTime;
  final bool initialAllDay;

  @override
  State<_DateTimeModal> createState() => _DateTimeModalState();
}

class _DateTimeModalState extends State<_DateTimeModal> {
  late DateTime _date = widget.initialDate;
  late TimeOfDayValue? _time = widget.initialTime;
  late bool _allDay = widget.initialAllDay;

  static final DateTime _today = DateUtils.dateOnly(DateTime.now());

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1990),
      lastDate: DateTime(_today.year + 5),
      helpText: 'Pilih tanggal acara',
    );
    if (picked != null && mounted) {
      setState(() => _date = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _time?.hour ?? 18,
        minute: _time?.minute ?? 30,
      ),
      helpText: 'Jam berapa? Bebas kok',
    );
    if (picked != null && mounted) {
      setState(() {
        _time = TimeOfDayValue(picked.hour, picked.minute);
        _allDay = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DuodleTheme.surface,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: DuodleTheme.xl,
        vertical: DuodleTheme.xxl,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DuodleTheme.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tanggal & waktu',
              style: DuodleTheme.script.copyWith(fontSize: 26),
            ),
            const SizedBox(height: DuodleTheme.xs),
            Text(
              'Kapan acaranya berlangsung?',
              style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
            ),
            const SizedBox(height: DuodleTheme.l),
            const Text('TANGGAL', style: DuodleTheme.sectionLabel),
            const SizedBox(height: DuodleTheme.s),
            Wrap(
              spacing: DuodleTheme.s,
              runSpacing: DuodleTheme.s,
              children: [
                _QuickChip(
                  label: 'Hari ini',
                  selected: _sameDay(_date, _today),
                  onTap: () => setState(() => _date = _today),
                ),
                _QuickChip(
                  label: 'Besok',
                  selected: _sameDay(
                    _date,
                    _today.add(const Duration(days: 1)),
                  ),
                  onTap: () => setState(
                    () => _date = _today.add(const Duration(days: 1)),
                  ),
                ),
                _QuickChip(
                  label: 'Pilih tanggal',
                  selected: !_sameDay(_date, _today) &&
                      !_sameDay(_date, _today.add(const Duration(days: 1))),
                  onTap: _pickDate,
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.s),
            Text(dateLabel(_date), style: DuodleTheme.listTitle),
            const SizedBox(height: DuodleTheme.l),
            const Text('WAKTU', style: DuodleTheme.sectionLabel),
            const SizedBox(height: DuodleTheme.s),
            Row(
              children: [
                const Expanded(
                  child: Text('Sepanjang hari', style: DuodleTheme.listTitle),
                ),
                PaperToggle(
                  value: _allDay,
                  onChanged: (v) => setState(() {
                    _allDay = v;
                    if (v) _time = null;
                  }),
                ),
              ],
            ),
            if (!_allDay) ...[
              const SizedBox(height: DuodleTheme.s),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _time == null
                          ? 'Belum ada jam — pilih bebas ya'
                          : _timeLabel(_time),
                      style: DuodleTheme.listTitle.copyWith(fontSize: 15),
                    ),
                  ),
                  _QuickChip(
                    label: 'Jam bebas',
                    icon: Icons.schedule,
                    selected: _time != null,
                    onTap: _pickTime,
                  ),
                ],
              ),
            ],
            const SizedBox(height: DuodleTheme.l),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      0,
                      DuodleTheme.minTouchTarget,
                    ),
                  ),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: DuodleTheme.s),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(_DateTimeDraft(date: _date, time: _time)),
                    style: FilledButton.styleFrom(
                      backgroundColor: DuodleTheme.primary,
                      foregroundColor: DuodleTheme.onPrimary,
                      minimumSize: const Size(
                        0,
                        DuodleTheme.minTouchTarget,
                      ),
                    ),
                    child: const Text('Pilih'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared bits ─────────────────────────────────────────────────────────────

class _SegmentedFilter extends StatelessWidget {
  const _SegmentedFilter({
    required this.options,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DuodleTheme.pageMargin),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: DuodleTheme.xs),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selectedIndex,
                child: InkWell(
                  onTap: () => onSelect(i),
                  borderRadius: BorderRadius.circular(
                    DuodleTheme.minTouchTarget,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: DuodleTheme.minTouchTarget,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selectedIndex
                          ? DuodleTheme.vanilla
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        DuodleTheme.minTouchTarget,
                      ),
                    ),
                    child: Text(
                      options[i],
                      style: DuodleTheme.title.copyWith(
                        fontSize: 15,
                        color: i == selectedIndex
                            ? DuodleTheme.primary
                            : DuodleTheme.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundAddButton extends StatelessWidget {
  const _RoundAddButton({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: DuodleTheme.minTouchTarget,
            height: DuodleTheme.minTouchTarget,
            decoration: const BoxDecoration(
              color: DuodleTheme.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.add,
              size: 24,
              color: DuodleTheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Dot(color: color, size: 8),
        const SizedBox(width: DuodleTheme.xs),
        Text(label, style: DuodleTheme.caption),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.minTouchTarget),
        child: Container(
          height: DuodleTheme.minTouchTarget,
          padding: const EdgeInsets.symmetric(horizontal: DuodleTheme.l),
          decoration: BoxDecoration(
            color: selected ? DuodleTheme.primary : DuodleTheme.vanilla,
            borderRadius: BorderRadius.circular(DuodleTheme.minTouchTarget),
            border: Border.all(
              color: selected
                  ? DuodleTheme.primary
                  : DuodleTheme.outlineDecorative,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? DuodleTheme.onPrimary
                      : DuodleTheme.inkMuted,
                ),
                const SizedBox(width: DuodleTheme.xs),
              ],
              Text(
                label,
                style: DuodleTheme.listTitle.copyWith(
                  fontSize: 14,
                  color: selected
                      ? DuodleTheme.onPrimary
                      : DuodleTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dirty-guard confirmation shared by both editors (contract: Buang / Lanjut
/// menulis). Returns true when the draft may be discarded.
Future<bool> _confirmDiscard(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Lanjut menulis'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text(
            'Buang',
            style: TextStyle(color: DuodleTheme.error),
          ),
        ),
      ],
    ),
  );
  return discard ?? false;
}

/// image_picker seam borrowed from the legacy demo (maxWidth 1440, quality
/// 82, 5 MB guard). Returns `(bytes, error)`:
///  * `(null, null)` — user cancelled, nothing changes;
///  * `(null, msg)`  — permission denied / unreadable / too big, friendly
///    message, no crash (SC-22B acceptance: denied → stay here).
Future<(Uint8List?, String?)> _pickPhotoBytes(ImageSource source) async {
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1440,
      maxHeight: 1440,
      imageQuality: 82,
    );
    if (file == null) return (null, null);
    if (await file.length() > 5 * 1024 * 1024) {
      return (null, 'Foto terlalu besar. Pilih foto di bawah 5 MB ya.');
    }
    return (await file.readAsBytes(), null);
  } catch (_) {
    return (
      null,
      source == ImageSource.camera
          ? 'Kamera belum bisa dibuka. Izinkan lewat pengaturan, atau '
                'pakai Galeri / Catatan saja.'
          : 'Foto belum bisa dibuka. Coba pilih kembali ya.',
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _timeLabel(TimeOfDayValue? time) => time == null
    ? 'Sepanjang hari'
    : '${time.hour.toString().padLeft(2, '0')}.'
          '${time.minute.toString().padLeft(2, '0')}';
