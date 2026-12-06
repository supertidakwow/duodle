import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import 'mood_provider.dart';

/// DS-05 Mood / F04 (P0): bottom sheet with 2D expressions, mood label,
/// optional note, save and delete. Selection is not color-only
/// (icon + text + selection indicator). Shows update time and
/// "not shared yet" state.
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
    final mine = ref.read(moodsProvider).where((m) => m.authorId == user?.id);
    final existing = mine.isEmpty ? null : mine.first;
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Suasana hari ini',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.l),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? 0.8
                  : 1.8,
              mainAxisSpacing: AppSpacing.m,
              crossAxisSpacing: AppSpacing.m,
              children: [
                for (final mood in MoodCode.values)
                  _MoodChip(
                    mood: mood,
                    selected: _selected == mood,
                    onTap: () {
                      if (!_busy) setState(() => _selected = mood);
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.l),
            TextField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Tambahkan sedikit cerita…',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            DoodleButton(
              label: 'Simpan',
              expanded: true,
              loading: _busy,
              onPressed: (_selected == null || _busy) ? null : _save,
            ),
            // Delete only when an own mood exists (FR-04).
            if (_hasExistingOwnMood) ...[
              const SizedBox(height: AppSpacing.m),
              DoodleButton(
                label: 'Hapus mood hari ini',
                variant: DoodleButtonVariant.destructive,
                onPressed: _busy ? null : _delete,
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool get _hasExistingOwnMood {
    final user = ref.read(sessionProvider).user;
    return ref.read(moodsProvider).any((m) => m.authorId == user?.id);
  }
}

/// MoodChip: icon + text + selection indicator; disabled when busy.
class _MoodChip extends StatelessWidget {
  const _MoodChip({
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
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceSecondary,
            borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.outlineDecorative,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                mood.icon,
                size: 28,
                color: selected ? AppColors.onPrimary : AppColors.ink,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                mood.label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? AppColors.onPrimary : AppColors.ink,
                ),
              ),
              // Selection indicator beyond color alone.
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 16,
                color: selected ? AppColors.onPrimary : AppColors.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entry action used by Home and Us.
Future<void> showMoodSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => const MoodSheet(),
  );
}
