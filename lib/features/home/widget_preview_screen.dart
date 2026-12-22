import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_controller.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../app/paper_widgets.dart';

class WidgetPreviewScreen extends ConsumerStatefulWidget {
  const WidgetPreviewScreen({super.key});
  @override
  ConsumerState<WidgetPreviewScreen> createState() => _WidgetPreviewState();
}

class _WidgetPreviewState extends ConsumerState<WidgetPreviewScreen> {
  int selected = 0;
  String _days() {
    final couple = ref.watch(sessionProvider).couple;
    if (couple == null || couple.relationshipStartDate == null) return '—';
    return ref.read(backendProvider).daysTogether(couple).toString();
  }
  @override
  Widget build(BuildContext context) => PaperPage('Widget layar utama', [
    const Text(
      'Pilih tampilan untuk melihat pratinjau.',
      style: TextStyle(color: muted),
    ),
    gap,
    Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < 4; i++)
          ChoiceChip(
            label: Text(['Hari bersama', 'Bunga', 'Tinta', 'Surat'][i]),
            selected: selected == i,
            onSelected: (_) => setState(() => selected = i),
          ),
      ],
    ),
    gap,
    ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 240),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: selected == 2 ? ink : sheet,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: line),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected == 0)
              Text(_days(), style: script.copyWith(fontSize: 60, color: clay))
            else
              Icon(
                selected == 1
                    ? Icons.local_florist_outlined
                    : selected == 2
                    ? Icons.nights_stay_outlined
                    : Icons.mail_outline,
                size: 54,
                color: selected == 2 ? blush : clay,
              ),
            const SizedBox(height: 12),
            Text(
              [
                'Hari bersama',
                'Sedikit hangat untuk harimu',
                'Dua orang. Satu ruang.',
                'Surat',
              ][selected],
              style: TextStyle(color: selected == 2 ? sheet : ink),
            ),
            const SizedBox(height: 8),
            Text(
              'Pratinjau',
              style: TextStyle(
                color: selected == 2 ? blush : muted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    ),
    gap,
    const Paper(
      Text(
        'Pemasangan widget Android belum tersedia.',
      ),
    ),
  ]);
}
