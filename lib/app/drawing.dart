import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';
import 'paper_widgets.dart';
import 'journal.dart' show dateLabel;

class Stroke {
  final Color color;
  final double width;
  final List<Offset> points = [];
  Stroke(this.color, this.width);
}

class Drawing {
  final List<Stroke> lines;
  final DateTime date;
  Drawing(this.lines) : date = DateTime.now();
}

class SketchPainter extends CustomPainter {
  final List<Stroke> lines;
  SketchPainter(this.lines);
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    c.drawColor(sheet, BlendMode.src);
    for (final line in lines) {
      final p = Paint()
        ..color = line.color
        ..strokeWidth = line.width * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      Offset at(Offset point) =>
          Offset(point.dx * size.width, point.dy * size.height);
      if (line.points.length == 1) {
        c.drawCircle(at(line.points.first), p.strokeWidth / 2, p);
        continue;
      }
      final path = Path();
      for (var i = 0; i < line.points.length; i++) {
        final pt = at(line.points[i]);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      c.drawPath(path, p..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(SketchPainter old) => true;
}

class DoodleGallery extends StatefulWidget {
  final List<Drawing> drawings;
  const DoodleGallery(this.drawings, {super.key});
  @override
  State<DoodleGallery> createState() => _GalleryState();
}

class _GalleryState extends State<DoodleGallery> {
  @override
  Widget build(BuildContext context) => PageBody([
    const Heading('Coretan'),
    gap,
    Paper(
      Column(
        children: [
          const Icon(Icons.gesture_rounded, size: 60, color: clay),
          smallGap,
          Text('Coretan kecil untukmu.', style: script.copyWith(fontSize: 28)),
          gap,
          FilledButton.icon(
            onPressed: () async {
              final d = await open<Drawing>(context, const CanvasPage());
              if (mounted && d != null) {
                setState(() => widget.drawings.insert(0, d));
              }
            },
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Mulai menggambar'),
          ),
        ],
      ),
      color: DuodleTheme.butterCard,
    ),
    const Section('Galeri doodle'),
    if (widget.drawings.isEmpty)
      const Text('Coretan yang kamu simpan akan muncul di sini.'),
    for (final d in widget.drawings) ...[
      gap,
      InkWell(
        onTap: () => open(
          context,
          PaperPage('Coretanmu', [
            AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(painter: SketchPainter(d.lines)),
            ),
            gap,
            Text(dateLabel(d.date)),
          ]),
        ),
        child: Paper(
          Column(
            children: [
              SizedBox.square(
                dimension: 140,
                child: CustomPaint(painter: SketchPainter(d.lines)),
              ),
              Text(dateLabel(d.date)),
            ],
          ),
        ),
      ),
    ],
  ]);
}

class CanvasPage extends StatefulWidget {
  const CanvasPage({super.key});
  @override
  State<CanvasPage> createState() => _CanvasState();
}

class _CanvasState extends State<CanvasPage> {
  final lines = <Stroke>[], undone = <Stroke>[];
  Color color = ink;
  double width = 0.012;
  bool erase = false;
  bool allowExit = false;
  int? pointer;
  @override
  Widget build(BuildContext context) => PopScope<Drawing>(
    canPop: allowExit || lines.isEmpty,
    onPopInvokedWithResult: (p, _) async {
      if (!p &&
          await confirm(
            context,
            'Tinggalkan coretan?',
            'Perubahan yang belum disimpan akan hilang.',
          ) &&
          context.mounted) {
        setState(() => allowExit = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context);
        });
      }
    },
    child: PaperPage('Kanvas doodle', [
      LayoutBuilder(
        builder: (c, box) {
          Offset point(Offset pos) => Offset(
            (pos.dx / box.maxWidth).clamp(0, 1),
            (pos.dy / box.maxWidth).clamp(0, 1),
          );
          return AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: line)),
              position: DecorationPosition.foreground,
              child: GestureDetector(
                onVerticalDragUpdate: (_) {},
                child: Listener(
                  onPointerDown: (e) {
                    if (pointer != null) return;
                    pointer = e.pointer;
                    setState(() {
                      undone.clear();
                      lines.add(
                        Stroke(erase ? sheet : color, erase ? width * 3 : width)
                          ..points.add(point(e.localPosition)),
                      );
                    });
                  },
                  onPointerMove: (e) {
                    if (pointer == e.pointer && lines.isNotEmpty) {
                      setState(
                        () => lines.last.points.add(point(e.localPosition)),
                      );
                    }
                  },
                  onPointerUp: (e) {
                    if (pointer == e.pointer) pointer = null;
                  },
                  onPointerCancel: (e) {
                    if (pointer == e.pointer) pointer = null;
                  },
                  child: CustomPaint(painter: SketchPainter(lines)),
                ),
              ),
            ),
          );
        },
      ),
      gap,
      Wrap(
        spacing: 4,
        children: [
          for (final entry in const {
            'Tinta': ink,
            'Tanah liat': clay,
            'Daun': DuodleTheme.leafDark,
            'Madu': DuodleTheme.honeyDark,
          }.entries)
            IconButton(
              tooltip: entry.key,
              onPressed: () => setState(() {
                color = entry.value;
                erase = false;
              }),
              icon: Icon(
                color == entry.value && !erase
                    ? Icons.check_circle
                    : Icons.circle,
                color: entry.value,
              ),
            ),
          IconButton(
            tooltip: 'Penghapus',
            isSelected: erase,
            onPressed: () => setState(() => erase = !erase),
            icon: const Icon(Icons.auto_fix_normal),
          ),
        ],
      ),
      Row(
        children: [
          const Text('Ukuran'),
          Expanded(
            child: Slider(
              value: width,
              min: 0.005,
              max: 0.04,
              onChanged: (v) => setState(() => width = v),
            ),
          ),
        ],
      ),
      Wrap(
        children: [
          IconButton(
            tooltip: 'Urungkan',
            onPressed: lines.isEmpty
                ? null
                : () => setState(() => undone.add(lines.removeLast())),
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Ulangi',
            onPressed: undone.isEmpty
                ? null
                : () => setState(() => lines.add(undone.removeLast())),
            icon: const Icon(Icons.redo),
          ),
          IconButton(
            tooltip: 'Bersihkan',
            onPressed: lines.isEmpty
                ? null
                : () async {
                    if (await confirm(
                          context,
                          'Bersihkan kanvas?',
                          'Semua garis akan dihapus.',
                        ) &&
                        mounted) {
                      setState(() {
                        lines.clear();
                        undone.clear();
                      });
                    }
                  },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      gap,
      FilledButton(
        onPressed: lines.isEmpty
            ? null
            : () => Navigator.pop(context, Drawing(List.of(lines))),
        child: const Text('Simpan coretan'),
      ),
    ]),
  );
}
