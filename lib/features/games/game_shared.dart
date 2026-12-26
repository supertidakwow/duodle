import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/network/connection.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/notice_strip.dart';
import '../../shared/widgets/paper_card.dart';
import '../doodle/doodle_screens.dart' show SketchPainter, SketchStroke;
import '../doodle/doodles_provider.dart';

/// Top-bar snackbar guard for games/actions that require an internet connection.
/// Offline 1-phone games pass `requiresInternet: false` and bypass immediately.
bool guardGameInternet(
  BuildContext context,
  WidgetRef ref, {
  required bool requiresInternet,
}) {
  if (!requiresInternet) return true;
  final status = ref.read(connectionProvider);
  if (status.unavailable) {
    NoticeStrip.show(context, 'Game ini butuh internet. ${status.label}.');
    return false;
  }
  return true;
}

/// Saves a finished game doodle to the shared Coretan gallery without schema
/// changes (note: `Doodle` currently persists stroke geometry only).
Future<bool> saveGameDoodle(
  BuildContext context,
  WidgetRef ref,
  List<SketchStroke> strokes,
) async {
  final lines = strokes
      .map((s) => List<Offset>.of(s.points))
      .where((p) => p.isNotEmpty)
      .toList();
  if (lines.isEmpty) return false;
  try {
    await ref
        .read(doodlesProvider.notifier)
        .save(lines: lines, mode: DoodleMode.shared);
    if (context.mounted) {
      NoticeStrip.show(context, 'Tersimpan ke Galeri Coretan');
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      NoticeStrip.show(context, 'Gagal menyimpan coretan. Coba lagi.');
    }
    return false;
  }
}

/// Shared paired-room guard scaffold matching LiveLocationScreen.
class UnpairedGameScaffold extends StatelessWidget {
  const UnpairedGameScaffold({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/us'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: Text(title),
      ),
      body: const EmptyState(
        icon: Icons.extension_outlined,
        title: 'Ruang belum aktif',
        message: 'Selesaikan pairing untuk main bareng di Buku Main.',
      ),
    );
  }
}

/// Warm scrapbook anti-peek curtain for 1-phone pass-and-play turns.
class PassPhoneCurtain extends StatelessWidget {
  const PassPhoneCurtain({
    super.key,
    required this.badge,
    required this.headline,
    required this.subtitle,
    required this.ctaLabel,
    required this.onContinue,
    this.icon = Icons.visibility_off_outlined,
  });

  final String badge;
  final String headline;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback onContinue;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      variant: PaperCardVariant.note,
      padding: const EdgeInsets.all(DuodleTheme.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DuodleTheme.m,
              vertical: DuodleTheme.xs,
            ),
            decoration: BoxDecoration(
              color: DuodleTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: DuodleTheme.line),
            ),
            child: Text(badge, style: DuodleTheme.caption),
          ),
          const SizedBox(height: DuodleTheme.l),
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: DuodleTheme.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: DuodleTheme.primary),
          ),
          const SizedBox(height: DuodleTheme.l),
          Text(
            headline,
            style: DuodleTheme.h2,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: DuodleTheme.s),
          Text(
            subtitle,
            style: DuodleTheme.body.copyWith(color: DuodleTheme.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: DuodleTheme.xl),
          DoodleButton(
            label: ctaLabel,
            expanded: true,
            onPressed: onContinue,
          ),
        ],
      ),
    );
  }
}

const _gameInks = <(String, Color)>[
  ('Tinta', DuodleTheme.ink),
  ('Terakota', DuodleTheme.primary),
  ('Zaitun', DuodleTheme.leafDark),
  ('Madu', DuodleTheme.honeyDark),
];

/// Minimal scrapbook drawing pad reusing SketchPainter + SketchStroke.
class DoodlePad extends StatefulWidget {
  const DoodlePad({
    super.key,
    required this.strokes,
    required this.onChanged,
    this.allowErase = true,
    this.locked = false,
  });

  final List<SketchStroke> strokes;
  final VoidCallback onChanged;
  final bool allowErase;
  final bool locked;

  @override
  State<DoodlePad> createState() => _DoodlePadState();
}

class _DoodlePadState extends State<DoodlePad> {
  Color _color = DuodleTheme.ink;
  int? _pointer;
  int _revision = 0;

  Offset _normalize(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _onDown(PointerDownEvent event, Size size) {
    if (widget.locked || _pointer != null || size.isEmpty) return;
    _pointer = event.pointer;
    widget.strokes.add(
      SketchStroke(
        points: [_normalize(event.localPosition, size)],
        color: _color,
      ),
    );
    setState(() => _revision++);
    widget.onChanged();
  }

  void _onMove(PointerMoveEvent event, Size size) {
    if (widget.locked ||
        _pointer != event.pointer ||
        widget.strokes.isEmpty ||
        size.isEmpty) {
      return;
    }
    widget.strokes.last.points.add(_normalize(event.localPosition, size));
    setState(() => _revision++);
  }

  void _onEnd(PointerEvent event) {
    if (_pointer == event.pointer) _pointer = null;
  }

  void _undo() {
    if (!widget.allowErase || widget.locked || widget.strokes.isEmpty) return;
    widget.strokes.removeLast();
    setState(() => _revision++);
    widget.onChanged();
  }

  void _clear() {
    if (!widget.allowErase || widget.locked || widget.strokes.isEmpty) return;
    widget.strokes.clear();
    setState(() => _revision++);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: DuodleTheme.sheet,
              borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
              border: Border.all(color: DuodleTheme.line, width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DuodleTheme.cardRadius - 1),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => _onDown(e, size),
                    onPointerMove: (e) => _onMove(e, size),
                    onPointerUp: _onEnd,
                    onPointerCancel: _onEnd,
                    child: CustomPaint(
                      painter: SketchPainter(
                        strokes: widget.strokes,
                        background: DuodleTheme.sheet,
                        revision: _revision,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: DuodleTheme.s),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: DuodleTheme.xs,
          runSpacing: DuodleTheme.xs,
          children: [
            Wrap(
              spacing: DuodleTheme.xs,
              runSpacing: DuodleTheme.xs,
              children: [
                for (final (name, color) in _gameInks)
                  Semantics(
                    button: true,
                    selected: _color == color,
                    label: 'Warna $name',
                    child: InkWell(
                      onTap: widget.locked
                          ? null
                          : () => setState(() => _color = color),
                      borderRadius: BorderRadius.circular(24),
                      child: SizedBox(
                        width: DuodleTheme.minTouchTarget,
                        height: DuodleTheme.minTouchTarget,
                        child: Center(
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _color == color
                                    ? DuodleTheme.ink
                                    : DuodleTheme.line,
                                width: _color == color ? 3 : 1.5,
                              ),
                            ),
                            child: _color == color
                                ? const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: DuodleTheme.onPrimary,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (widget.allowErase)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Urungkan',
                    onPressed: (widget.locked || widget.strokes.isEmpty)
                        ? null
                        : _undo,
                    icon: const Icon(Icons.undo_rounded, color: DuodleTheme.ink),
                  ),
                  IconButton(
                    tooltip: 'Bersihkan',
                    onPressed: (widget.locked || widget.strokes.isEmpty)
                        ? null
                        : _clear,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: DuodleTheme.ink,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Plays back `strokes` progressively with a finite AnimationController so
/// `pumpAndSettle()` always terminates cleanly.
class StrokeReplayCanvas extends StatefulWidget {
  const StrokeReplayCanvas({super.key, required this.strokes});

  final List<SketchStroke> strokes;

  @override
  State<StrokeReplayCanvas> createState() => _StrokeReplayCanvasState();
}

class _StrokeReplayCanvasState extends State<StrokeReplayCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  int get _totalPoints =>
      widget.strokes.fold<int>(0, (sum, s) => sum + s.points.length);

  @override
  void initState() {
    super.initState();
    final ms = (widget.strokes.length * 260).clamp(450, 1800);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SketchStroke> _visibleStrokes(double t) {
    final total = _totalPoints;
    if (total == 0 || t >= 1.0) return widget.strokes;
    var remaining = (total * t).ceil().clamp(0, total);
    final result = <SketchStroke>[];
    for (final stroke in widget.strokes) {
      if (remaining <= 0) break;
      if (stroke.points.length <= remaining) {
        result.add(stroke);
        remaining -= stroke.points.length;
      } else {
        result.add(
          SketchStroke(
            points: stroke.points.sublist(0, remaining),
            color: stroke.color,
            width: stroke.width,
          ),
        );
        remaining = 0;
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _controller.value = 1.0,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: DuodleTheme.sheet,
            borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
            border: Border.all(color: DuodleTheme.line, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DuodleTheme.cardRadius - 1),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final done = _controller.value >= 1.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: SketchPainter(
                        strokes: _visibleStrokes(_controller.value),
                        background: DuodleTheme.sheet,
                        revision: (_controller.value * 1000).round(),
                      ),
                    ),
                    if (!done)
                      Positioned(
                        right: DuodleTheme.s,
                        bottom: DuodleTheme.s,
                        child: TextButton(
                          onPressed: () => _controller.value = 1.0,
                          style: TextButton.styleFrom(
                            backgroundColor: DuodleTheme.vanilla,
                            foregroundColor: DuodleTheme.ink,
                            padding: const EdgeInsets.symmetric(
                              horizontal: DuodleTheme.m,
                              vertical: DuodleTheme.xs,
                            ),
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('Lewati'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny dialog for writing custom couple inside-joke prompts.
Future<String?> showCustomPromptDialog(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Tulis soal sendiri'),
      content: TextField(
        controller: controller,
        maxLength: 60,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          hintText: 'Tulis soal atau inside joke kalian...',
        ),
        onSubmitted: (value) {
          final trimmed = value.trim();
          if (trimmed.isNotEmpty) Navigator.of(dialogContext).pop(trimmed);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final trimmed = controller.text.trim();
            if (trimmed.isEmpty) return;
            Navigator.of(dialogContext).pop(trimmed);
          },
          child: const Text('Pakai'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}
