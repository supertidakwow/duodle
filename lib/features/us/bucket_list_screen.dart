import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/mock_backend.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/partner_required.dart';
import 'bucket_provider.dart';

/// SC-26 / DS-12 "Bucket List": shared dream checklist owned by the Kita
/// tab. Progress line + thin bar, checkbox rows (both members may toggle),
/// per-row ⋮ menu (Ubah / Hapus) and a single-CTA empty state. The editor
/// (SC-27) is a bottom sheet with one title field. No navbar — this route
/// lives outside the shell.
class BucketListScreen extends ConsumerWidget {
  const BucketListScreen({super.key});

  Future<void> _openEditor(BuildContext context, WidgetRef ref,
      [BucketItem? item]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BucketEditorSheet(item: item),
    );
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, BucketItem item) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Hapus impian?',
      message:
          '“${item.title}” akan hilang dari daftar kalian berdua dan tidak '
          'bisa dikembalikan.',
      confirmLabel: 'Hapus',
      variant: ConfirmationVariant.destructive,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(bucketProvider.notifier).delete(item.id);
    } on ConflictException catch (e) {
      ref.read(bucketProvider.notifier).refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A shared dream list needs both people.
    final session = ref.watch(sessionProvider);
    if (session.user == null || session.couple == null || !session.isPaired) {
      return const PartnerRequiredScreen();
    }
    final items = ref.watch(bucketProvider);
    final done = items.where((i) => i.done).length;
    final total = items.length;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: back + title + progress + add (DS-12).
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.s,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.s,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Kembali ke Kita',
                    onPressed: () => popOrGo(context, '/us'),
                    icon: const Icon(Icons.arrow_back,
                        color: DuodleTheme.ink),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bucket List', style: DuodleTheme.h1),
                        const SizedBox(height: 2),
                        Text(
                          total == 0
                              ? 'Belum ada impian'
                              : '$done dari $total selesai',
                          style: DuodleTheme.caption,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: DuodleTheme.minTouchTarget,
                    height: DuodleTheme.minTouchTarget,
                    child: Tooltip(
                      message: 'Tambah impian',
                      child: FilledButton(
                        onPressed: () => _openEditor(context, ref),
                        style: FilledButton.styleFrom(
                          backgroundColor: DuodleTheme.primary,
                          foregroundColor: DuodleTheme.onPrimary,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                                DuodleTheme.cardRadius),
                          ),
                        ),
                        child: const Icon(Icons.add, size: 24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Thin progress bar under the header.
            if (total > 0)
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: DuodleTheme.pageMargin),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
                  child: LinearProgressIndicator(
                    value: done / total,
                    minHeight: 6,
                    backgroundColor: DuodleTheme.line,
                    color: DuodleTheme.primary,
                  ),
                ),
              ),
            const SizedBox(height: DuodleTheme.m),
            Expanded(
              child: items.isEmpty
                  ? EmptyState(
                      icon: Icons.checklist_rounded,
                      title: 'Belum ada impian',
                      message:
                          'Tulis satu hal yang ingin kalian lakukan bersama.',
                      ctaLabel: 'Tambah impian',
                      onCta: () => _openEditor(context, ref),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        DuodleTheme.pageMargin,
                        0,
                        DuodleTheme.pageMargin,
                        DuodleTheme.xxl,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: DuodleTheme.m),
                      itemBuilder: (context, i) {
                        final item = items[i];
                        return _BucketRow(
                          item: item,
                          onToggle: () => _toggle(context, ref, item),
                          onEdit: () => _openEditor(context, ref, item),
                          onDelete: () => _delete(context, ref, item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(
      BuildContext context, WidgetRef ref, BucketItem item) async {
    try {
      await ref.read(bucketProvider.notifier).toggle(item);
    } on ConflictException catch (e) {
      // SC-26 acceptance: stale write → reload, then the row reflects truth.
      ref.read(bucketProvider.notifier).refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

/// One checklist row: checkbox + title + provenance line + ⋮ menu.
class _BucketRow extends ConsumerWidget {
  const _BucketRow({
    required this.item,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final BucketItem item;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final couple = ref.watch(sessionProvider).couple;
    final backend = ref.read(backendProvider);

    String nameOf(String? id) {
      if (id == null) return 'Pasangan';
      if (id == user?.id) return 'Kamu';
      if (id == couple?.partnerId) return couple?.partnerName ?? 'Pasangan';
      return backend.userOf(id)?.displayName ?? 'Pasangan';
    }

    final subtitle = item.done
        ? 'Diusulkan ${nameOf(item.authorId)} · selesai '
            '${dayMonthLabel(item.completedAt!)}'
        : 'Diusulkan ${nameOf(item.authorId)}';

    return Material(
      // DS-12: completed items read as vanilla paper with muted text —
      // present, not struck out; the meta line carries "selesai <date>".
      color: item.done ? DuodleTheme.vanilla : DuodleTheme.surface,
      borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
          border: Border.all(
            color: item.done ? DuodleTheme.outlineDecorative : DuodleTheme.line,
            width: 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Checkbox: 48 dp hit target, state by icon + fill, never color
            // alone.
            SizedBox(
              width: DuodleTheme.minTouchTarget,
              height: DuodleTheme.minTouchTarget,
              child: Checkbox(
                value: item.done,
                onChanged: (_) => onToggle(),
                shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.all(Radius.circular(DuodleTheme.s)),
                ),
                activeColor: DuodleTheme.primary,
                checkColor: DuodleTheme.onPrimary,
                side: const BorderSide(color: DuodleTheme.outline, width: 1.5),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            Expanded(
              child: InkWell(
                // Tapping the text toggles too — same action, bigger target.
                onTap: onToggle,
                borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DuodleTheme.xs,
                    vertical: DuodleTheme.m,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: DuodleTheme.listTitle.copyWith(
                          fontSize: 15,
                          color: item.done
                              ? DuodleTheme.inkMuted
                              : DuodleTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: DuodleTheme.listSubtitle.copyWith(
                          color: item.done
                              ? DuodleTheme.inkMuted
                              : DuodleTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Opsi impian',
              icon: const Icon(Icons.more_vert, color: DuodleTheme.muted),
              onSelected: (value) =>
                  value == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Ubah')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Hapus',
                    style: TextStyle(color: DuodleTheme.error),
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

/// SC-27: minimal bottom-sheet editor — one title field, Simpan/Batal.
/// Add when `item` is null, rename otherwise. 409 → reload + message.
class _BucketEditorSheet extends ConsumerStatefulWidget {
  const _BucketEditorSheet({this.item});
  final BucketItem? item;

  @override
  ConsumerState<_BucketEditorSheet> createState() =>
      _BucketEditorSheetState();
}

class _BucketEditorSheetState extends ConsumerState<_BucketEditorSheet> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.item?.title ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _controller.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Tulis dulu impiannya, ya.');
      return;
    }
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    final notifier = ref.read(bucketProvider.notifier);
    try {
      final item = widget.item;
      if (item == null) {
        await notifier.add(title);
      } else {
        await notifier.rename(item, title);
      }
      if (mounted) Navigator.of(context).pop();
    } on ConflictException catch (e) {
      notifier.refresh();
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '${e.message} Judulmu tetap tersimpan di sini.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Belum tersimpan. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: DuodleTheme.pageMargin,
        right: DuodleTheme.pageMargin,
        bottom: MediaQuery.viewInsetsOf(context).bottom + DuodleTheme.l,
        top: DuodleTheme.s,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.item == null ? 'Tambah impian' : 'Ubah impian',
            style: DuodleTheme.h2,
          ),
          const SizedBox(height: DuodleTheme.xs),
          Text(
            'Satu kalimat saja — cukup untuk diingat bersama.',
            style: DuodleTheme.caption,
          ),
          const SizedBox(height: DuodleTheme.l),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(
              labelText: 'Impian',
              counterText: '',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: DuodleTheme.s),
            Row(
              children: [
                const Icon(Icons.priority_high_rounded,
                    size: 16, color: DuodleTheme.error),
                const SizedBox(width: DuodleTheme.xs),
                Expanded(
                  child: Text(_error!,
                      style:
                          DuodleTheme.body.copyWith(color: DuodleTheme.error)),
                ),
              ],
            ),
          ],
          const SizedBox(height: DuodleTheme.l),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _busy ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize:
                        const Size(0, DuodleTheme.minTouchTarget),
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: DuodleTheme.m),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: DuodleTheme.primary,
                    foregroundColor: DuodleTheme.onPrimary,
                    minimumSize:
                        const Size(0, DuodleTheme.minTouchTarget),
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
    );
  }
}
