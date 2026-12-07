import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import 'mood_provider.dart';

/// DS-05 Mood / F04 (P0): mood picker presented as a centered popup
/// (per user preference) with the design's card grid, optional note,
/// share status footnote, Hapus + Simpan actions. Selection is not
/// color-only (icon + text + check badge).
class MoodSheet extends ConsumerStatefulWidget {
  const MoodSheet({super.key});

  @override
  ConsumerState<MoodSheet> createState() => _MoodSheetState();
}

class _MoodSheetState extends ConsumerState<MoodSheet> {
  MoodCode? _selected;
  final _noteController = TextEditingController();
  bool _busy = false;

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
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final mood = _selected;
    if (mood == null) return;
    setState(() => _busy = true);
    await ref
        .read(moodsProvider.notifier)
        .setMood(mood, _noteController.text.trim());
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Mood tersimpan.')));
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    await ref.read(moodsProvider.notifier).deleteOwn();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final partner = ref.watch(
      sessionProvider.select((s) => s.couple?.partnerName ?? 'Raka'),
    );
    final mine = ref
        .watch(moodsProvider)
        .where((m) => m.authorId == user?.id)
        .firstOrNull;
    final hasExisting = mine != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Suasana hari ini',
                    style: TextStyle(
                      fontFamily: DuodleTheme.fontDisplay,
                      fontSize: 26,
                      color: DuodleTheme.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.cancel_outlined,
                      color: DuodleTheme.muted),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.m),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio:
                  MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1.2 : 2.1,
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
              decoration: const InputDecoration(
                counterText: '',
                hintText: 'Hujan lagi di jalan kalian…',
              ),
            ),
            const SizedBox(height: DuodleTheme.s),
            // Share status footnote (FR-08 author-only, no read pressure).
            Row(
              children: [
                const Icon(Icons.lock_outline,
                    size: 14, color: DuodleTheme.muted),
                const SizedBox(width: DuodleTheme.xs),
                Expanded(
                  child: Text(
                    hasExisting
                        ? 'Dibagikan ke $partner · '
                              '${DateFormat.Hm().format(mine.updatedAt ?? DateTime.now())}'
                        : 'Belum dibagikan ke $partner',
                    style: DuodleTheme.listSubtitle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.m),
            Row(
              children: [
                if (hasExisting)
                  TextButton(
                    onPressed: _busy ? null : _delete,
                    style: TextButton.styleFrom(
                      foregroundColor: DuodleTheme.primary,
                    ),
                    child: const Text('Hapus mood'),
                  ),
                Expanded(
                  child: FilledButton(
                    onPressed: (_selected == null || _busy) ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: DuodleTheme.primary,
                      foregroundColor: DuodleTheme.onPrimary,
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
    );
  }
}

/// Mood option card: vanilla paper when idle, terracotta when selected with
/// a check badge — selection is never color-only.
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

/// Centered popup used by Home and Us (user preference over bottom sheet).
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

/// Entry action used by Home and Us.
Future<void> showMoodSheet(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => const MoodDialog(),
  );
}
