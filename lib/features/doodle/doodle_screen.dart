import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/drawing.dart';
import '../../app/journal.dart' show dateLabel;
import '../../app/paper_widgets.dart' as paper;
import '../../app/theme/app_theme.dart' as theme;
import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../memories/memories_provider.dart';

/// DS-13/DS-14 (F11, P1): Doodle tab — canvas and gallery wired to the
/// session-backed drawing list. Sent doodles appear in the shared room.
class DoodleScreen extends ConsumerWidget {
  const DoodleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final drawings = ref.watch(drawingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Doodle')),
      body: SafeArea(
        top: false,
        child: paper.PageBody([
          paper.Heading('Buku coretan'),
          paper.gap,
          paper.Paper(
            Column(
              children: [
                const Icon(Icons.gesture_rounded, size: 60, color: DuodleTheme.clay),
                paper.smallGap,
                Text('Satu garis dulu.', style: theme.script.copyWith(fontSize: 34)),
                paper.gap,
                FilledButton.icon(
                  onPressed: () async {
                    final d = await paper.open<Drawing>(context, const CanvasPage());
                    if (d != null) {
                      ref.read(drawingsProvider.notifier).add(d);
                    }
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Mulai menggambar'),
                ),
                if (session.isPaired) ...[
                  paper.smallGap,
                  Text(
                    'Coretan tersimpan di ruang kalian.',
                    style: const TextStyle(color: DuodleTheme.muted, fontSize: 14),
                  ),
                ],
              ],
            ),
            color: DuodleTheme.butterCard,
          ),
          const paper.Section('Galeri doodle'),
          if (drawings.isEmpty)
            const Text('Coretan yang kamu simpan akan muncul di sini.'),
          for (final drawing in drawings) ...[
            paper.gap,
            InkWell(
              onTap: () => paper.open(
                context,
                paper.PaperPage('Coretanmu', [
                  AspectRatio(
                    aspectRatio: 1,
                    child: CustomPaint(painter: SketchPainter(drawing.lines)),
                  ),
                  paper.gap,
                  Text(dateLabel(drawing.date)),
                ]),
              ),
              child: paper.Paper(
                Column(
                  children: [
                    SizedBox.square(
                      dimension: 140,
                      child: CustomPaint(painter: SketchPainter(drawing.lines)),
                    ),
                    Text(dateLabel(drawing.date)),
                  ],
                ),
              ),
            ),
          ],
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: DuodleTheme.clay,
        foregroundColor: DuodleTheme.onPrimary,
        icon: const Icon(Icons.draw_outlined),
        label: const Text('Gambar'),
        onPressed: () async {
          final d = await paper.open<Drawing>(context, const CanvasPage());
          if (d != null) {
            ref.read(drawingsProvider.notifier).add(d);
          }
        },
      ),
    );
  }
}
