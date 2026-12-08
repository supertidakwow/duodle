import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import 'mood_provider.dart';

/// SC-11 / DS-05 Mood Sheet (P0): a real modal bottom sheet (PaperSheet —
/// drag handle, title row "Suasana hari ini" + close, theme surface shape),
/// not a centered popup and not a new page (NAV-10: sheets sit over a root).
///
/// Six mood chips carry icon + label + a selection check, so selection is
/// never color-only. The optional note is capped at 280 chars. Dismissing
/// after edits (X, barrier tap, drag handle or Android back) routes through
/// the NAV-05 dirty guard ("Buang perubahan?" / Batal / Buang). Barrier taps
/// and back go through [PopScope] (`maybePop`); the SDK's own drag handle is
/// disabled because it pops the route directly, and [MoodSheet] draws its
/// own handle that calls the same guarded close path. Simpan commits; while
/// offline the result is labelled honestly as pending on the device.
class MoodSheet extends ConsumerStatefulWidget {
  const MoodSheet({super.key, this.showHandle = false});

  /// True when presented by [showMoodSheet] as a bottom sheet: draws the
  /// guarded drag handle. The dialog variant stays handle-less.
  final bool showHandle;

  @override
  ConsumerState<MoodSheet> createState() => _MoodSheetState();
}

class _MoodSheetState extends ConsumerState<MoodSheet> {
  MoodCode? _selected;
  MoodCode? _initialSelected;
  String _initialNote = '';
  final _noteController = TextEditingController();
  bool _busy = false;
  bool _askingDiscard = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user;
    final existing = ref
        .read(moodsProvider)
        .where((m) => m.authorId == user?.id)
        .firstOrNull;
    if (existing != null) {
      _selected = MoodCode.values
          .where((m) => m.name == existing.moodCode)
          .firstOrNull;
      _noteController.text = existing.note ?? '';
    }
    _initialSelected = _selected;
    _initialNote = _noteController.text;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// NAV-05: selection or note changed since the sheet opened.
  bool get _dirty =>
      (_selected != _initialSelected ||
       _noteController.text != _initialNote);

  /// Close path shared by the X button, the drag handle, the barrier and
  /// Android back.
  Future<void> _requestClose() async {
    if (_busy || _askingDiscard) return;
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    _askingDiscard = true;
    final discard = await ConfirmationDialog.show(
      context,
      title: 'Buang perubahan?',
      message: 'Pilihan atau catatanmu belum disimpan.',
      confirmLabel: 'Buang',
      variant: ConfirmationVariant.destructive,
    );
    _askingDiscard = false;
    if (discard && mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    final mood = _selected;
    if (mood == null || _busy) return;
    setState(() => _busy = true);
    // Mock backend commits instantly; when the session is offline the
    // honest label is "pending on device", never "shared".
    final offline = ref.read(sessionProvider).offline;
    await ref
        .read(moodsProvider.notifier)
        .setMood(mood, _noteController.text.trim());
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // Commit path: pop directly, the dirty guard does not apply.
    Navigator.pop(context);
    // Success needs no snackbar: the home mood card visibly updates and the
    // section header shows "Diperbarui HH.mm". A floating snackbar here would
    // only cover the bottom of the screen. Offline keeps its honest notice.
    if (offline) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Tersimpan di perangkat, menunggu koneksi.'),
        ),
      );
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(moodsProvider.notifier).deleteOwn();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    // Deletion is invisible elsewhere on screen (the card resets to "Belum
    // dipilih"), so this one snackbar is the only feedback.
    messenger.showSnackBar(
      const SnackBar(content: Text('Mood hari ini dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final offline = ref.watch(sessionProvider.select((s) => s.offline));
    final partner = ref.watch(
      sessionProvider.select((s) => s.couple?.partnerName ?? 'Raka'),
    );
    final mine = ref
        .watch(moodsProvider)
        .where((m) => m.authorId == user?.id)
        .firstOrNull;
    final hasExisting = mine != null;

    return PopScope<Object?>(
      // Barrier taps and Android back call `maybePop`, so this guard sees
      // them; the SDK drag handle is disabled (it would pop directly) and
      // the sheet's own handle below calls [_requestClose] instead.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose();
      },
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              widget.showHandle ? 0 : DuodleTheme.xs,
              DuodleTheme.pageMargin,
              DuodleTheme.l,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.showHandle)
                  // Guarded drag handle: tap or drag-down closes through
                  // the same dirty-confirm path as X / barrier / back.
                  Semantics(
                    label: 'Tutup',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _requestClose,
                      onVerticalDragEnd: (details) {
                        if (details.primaryVelocity != null &&
                            details.primaryVelocity! > 300) {
                          _requestClose();
                        }
                      },
                      child: SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 4,
                            decoration: BoxDecoration(
                              color: DuodleTheme.line,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Suasana hari ini',
                        style: TextStyle(
                          fontFamily: DuodleTheme.fontDisplay,
                          fontSize: 24,
                          color: DuodleTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: _requestClose,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: DuodleTheme.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DuodleTheme.m),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio:
                      MediaQuery.textScalerOf(context).scale(1) > 1.3
                      ? 1.2
                      : 2.1,
                  mainAxisSpacing: DuodleTheme.m,
                  crossAxisSpacing: DuodleTheme.m,
                  children: [
                    for (final mood in MoodCode.values)
                      _MoodCard(
                        mood: mood,
                        selected: _selected == mood,
                        onTap: () {
                          if (!_busy) setState(() => _selected = mood);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: DuodleTheme.l),
                Text('Catatan (opsional)', style: DuodleTheme.listSubtitle),
                const SizedBox(height: DuodleTheme.xs),
                TextField(
                  controller: _noteController,
                  maxLines: 2,
                  maxLength: 280,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'Hujan lagi di jalan kalian…',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: DuodleTheme.s),
                // Privacy footnote + honest share status (FR-08). Never
                // claims "dibagikan" before a commit, and labels the
                // offline commit as pending on the device.
                Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 14,
                      color: DuodleTheme.muted,
                    ),
                    const SizedBox(width: DuodleTheme.xs),
                    Expanded(
                      child: Text(
                        'Hanya kalian berdua yang melihat ini.',
                        style: DuodleTheme.listSubtitle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DuodleTheme.xs),
                Text(
                  hasExisting
                      ? (offline
                            ? 'Tersimpan di perangkat, menunggu koneksi'
                            : 'Dibagikan ke $partner · '
                                  '${DateFormat.Hm().format(mine.updatedAt ?? DateTime.now())}')
                      : 'Belum dibagikan ke $partner',
                  style: DuodleTheme.listSubtitle,
                ),
                const SizedBox(height: DuodleTheme.m),
                Row(
                  children: [
                    if (hasExisting)
                      TextButton(
                        onPressed: _busy ? null : _delete,
                        style: TextButton.styleFrom(
                          // Pen DS-05: destructive action reads in error.
                          foregroundColor: DuodleTheme.error,
                        ),
                        child: const Text('Hapus mood'),
                      ),
                    Expanded(
                      child: FilledButton(
                        onPressed: (_selected == null || _busy) ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: DuodleTheme.primary,
                          foregroundColor: DuodleTheme.onPrimary,
                          minimumSize: const Size.fromHeight(
                            DuodleTheme.minTouchTarget,
                          ),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: DuodleTheme.onPrimary,
                                ),
                              )
                            : const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mood option card: vanilla paper when idle, terracotta when selected with
/// a check badge — selection is never color-only (icon + text + check).
class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final MoodCode mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: mood.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: selected ? DuodleTheme.primary : DuodleTheme.vanilla,
            borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
            border: Border.all(
              color: selected ? DuodleTheme.primary : DuodleTheme.line,
              width: 1,
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      mood.icon,
                      size: 24,
                      color: selected
                          ? DuodleTheme.onPrimary
                          : DuodleTheme.ink,
                    ),
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      mood.label,
                      style: TextStyle(
                        fontFamily: DuodleTheme.fontBody,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: selected
                            ? DuodleTheme.onPrimary
                            : DuodleTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(
                    Icons.check_circle,
                    size: 16,
                    color: DuodleTheme.onPrimary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Legacy centered popup kept for compatibility. The v0.3 entry point
/// [showMoodSheet] presents [MoodSheet] as a real bottom sheet instead.
class MoodDialog extends StatelessWidget {
  const MoodDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DuodleTheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: DuodleTheme.xl),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: const Padding(
          padding: EdgeInsets.all(DuodleTheme.l),
          child: MoodSheet(),
        ),
      ),
    );
  }
}

/// Entry action used by Home (SC-10 tap mood sendiri → SC-11). Real modal
/// bottom sheet with the theme PaperSheet (surface, rounded top). The SDK
/// drag handle is off ([MoodSheet] draws its own guarded handle) so every
/// dismiss path — handle, X, barrier, back — passes the dirty confirm.
/// Root navigator: the sheet is pushed from inside the shell branch, and
/// NAV-10 wants it over the whole shell — navbar behind a non-interactive
/// scrim — not sandwiched under the capsule bar (extendBody paints the bar
/// above branch-route sheets and steals their bottom-edge taps).
Future<void> showMoodSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    showDragHandle: false,
    builder: (sheetContext) => const MoodSheet(showHandle: true),
  );
}
