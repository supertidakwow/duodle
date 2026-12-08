/// F11 / SC-28–SC-30 — doodle canvas, gallery and detail (v0.3 P1).
///
/// IA per the navigation contract: the canvas is NOT a fifth tab. The center
/// Coretan button pushes `/doodle?return=<branch>` over whichever branch is
/// current, and canvas ↔ gallery always REPLACE each other while carrying the
/// same return branch, so the two never stack twice (NAV-03). Both routes live
/// outside the shell, so no navbar is ever shown over them.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/config/feature_flags.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/paper_card.dart';
import 'doodles_provider.dart';

// ── Shared internals ────────────────────────────────────────────────────────

/// One drawn stroke: normalized points (0..1 on the drawing surface) plus the
/// attributes used while drawing. Normalized geometry is what the domain model
/// persists (`Doodle.lines`), so the same painter scales across viewports
/// (FR-18) — a thumbnail and a full-screen sketch render proportionally.
class SketchStroke {
  SketchStroke({
    required this.points,
    this.color = DuodleTheme.ink,
    this.width = defaultWidth,
  });

  /// Stroke thickness as a fraction of the shorter canvas side, so it scales
  /// with the surface instead of being a fixed pixel value.
  static const double defaultWidth = 0.012;

  final List<Offset> points;
  final Color color;
  final double width;
}

/// CustomPainter for normalized strokes on a paper surface.
///
/// [band] draws the decorative vanilla strip from DS-13; thumbnails and the
/// detail view pass `false` so saved work reads as plain paper (DS-14).
class SketchPainter extends CustomPainter {
  const SketchPainter({
    required this.strokes,
    this.background = DuodleTheme.sheet,
    this.band = false,
    this.revision = 0,
  });

  final List<SketchStroke> strokes;
  final Color background;
  final bool band;

  /// Bump to force a repaint when [strokes] is mutated in place (live drawing).
  final int revision;

  static Offset _unscale(Offset point, Size size) =>
      Offset(point.dx * size.width, point.dy * size.height);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    if (band) {
      canvas.drawRect(
        Rect.fromLTRB(
          0,
          size.height * 0.25,
          size.width,
          size.height * 0.65,
        ),
        Paint()..color = DuodleTheme.vanilla,
      );
    }

    final unit = size.shortestSide;
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final thickness = stroke.width * unit;
      if (stroke.points.length == 1) {
        // A tap leaves a dot rather than an invisible zero-length path.
        canvas.drawCircle(
          _unscale(stroke.points.first, size),
          thickness / 2,
          Paint()..color = stroke.color,
        );
        continue;
      }
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      for (var i = 0; i < stroke.points.length; i++) {
        final point = _unscale(stroke.points[i], size);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant SketchPainter oldDelegate) =>
      oldDelegate.revision != revision ||
      !identical(oldDelegate.strokes, strokes) ||
      oldDelegate.band != band ||
      oldDelegate.background != background;
}

/// Brush palette — DuodleTheme tokens only, never new hex.
const _brushes = <(String, Color)>[
  ('Tinta', DuodleTheme.ink),
  ('Terakota', DuodleTheme.primary),
  ('Zaitun', DuodleTheme.leafDark),
  ('Madu', DuodleTheme.honeyDark),
];

/// Three width presets (FR-18 "brush size"), as fractions of the short side.
const _widths = <(String, double)>[
  ('Kecil', 0.006),
  ('Sedang', SketchStroke.defaultWidth),
  ('Besar', 0.022),
];

/// Eraser pick radius, as a fraction of the shorter canvas side.
const _eraseRadius = 0.035;

String _galleryLocation(String? returnTo) =>
    '/doodles?return=${Uri.encodeComponent(returnTo ?? '/home')}';

String _canvasLocation(String? returnTo) =>
    '/doodle?return=${Uri.encodeComponent(returnTo ?? '/home')}';

// ── SC-29 · DS-13 — canvas ───────────────────────────────────────────────────

/// Full-screen drawing surface opened by the center Coretan action.
///
/// * Close (X) on the left, `Coretan` title, gallery icon on the right.
/// * Gallery and both commit actions REPLACE this route with `/doodles?return=…`
///   so canvas and gallery never stack twice (NAV-03).
/// * Leaving with unsaved strokes asks Buang / Batal (dirty guard).
/// * `Simpan` = private to the author, `Kirim` = shared (FR-27, no auto-share).
class DoodleCanvasScreen extends ConsumerStatefulWidget {
  const DoodleCanvasScreen({super.key, this.returnTo});

  /// Branch location to fall back to (NAV-03); `/home` when reached externally.
  final String? returnTo;

  @override
  ConsumerState<DoodleCanvasScreen> createState() => _DoodleCanvasScreenState();
}

class _DoodleCanvasScreenState extends ConsumerState<DoodleCanvasScreen> {
  final List<SketchStroke> _strokes = [];
  final List<List<SketchStroke>> _undo = [];
  final List<List<SketchStroke>> _redo = [];

  Color _color = DuodleTheme.ink;
  double _width = SketchStroke.defaultWidth;
  bool _erasing = false;

  /// One active pointer id, so a second finger never corrupts a stroke.
  int? _pointer;
  int _revision = 0;
  bool _historyPushedForGesture = false;
  bool _allowExit = false;
  DoodleMode? _saving;

  bool get _dirty => _strokes.isNotEmpty && !_allowExit;
  bool get _committed => _allowExit;

  void _pushHistory() {
    _undo.add(List<SketchStroke>.of(_strokes));
    _redo.clear();
  }

  void _touch() => setState(() => _revision++);

  Offset _normalize(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _onPointerDown(PointerDownEvent event, Size size) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _historyPushedForGesture = false;
    final point = _normalize(event.localPosition, size);
    if (_erasing) {
      _eraseAt(point, size);
      return;
    }
    _pushHistory();
    _historyPushedForGesture = true;
    setState(() {
      _strokes.add(SketchStroke(points: [point], color: _color, width: _width));
    });
    _touch();
  }

  void _onPointerMove(PointerMoveEvent event, Size size) {
    if (_pointer != event.pointer || _strokes.isEmpty) return;
    final point = _normalize(event.localPosition, size);
    if (_erasing) {
      _eraseAt(point, size);
      return;
    }
    setState(() => _strokes.last.points.add(point));
    _touch();
  }

  void _onPointerEnd(PointerEvent event) {
    if (_pointer == event.pointer) _pointer = null;
  }

  /// Eraser removes whole strokes it touches. The persisted model stores
  /// geometry only, so paint-over erasing could not round-trip; this keeps
  /// every other stroke intact (FR-18 acceptance).
  void _eraseAt(Offset normalized, Size size) {
    final pixel = Offset(normalized.dx * size.width, normalized.dy * size.height);
    final radius = _eraseRadius * size.shortestSide;
    final kept = <SketchStroke>[];
    var removed = 0;
    for (final stroke in _strokes) {
      final hit = stroke.points.any(
        (p) =>
            (Offset(p.dx * size.width, p.dy * size.height) - pixel).distance <=
            radius,
      );
      if (hit) {
        removed++;
      } else {
        kept.add(stroke);
      }
    }
    if (removed == 0) return;
    if (!_historyPushedForGesture) {
      _pushHistory();
      _historyPushedForGesture = true;
    }
    setState(() {
      _strokes
        ..clear()
        ..addAll(kept);
    });
    _touch();
  }

  void _undoStroke() {
    if (_undo.isEmpty) return;
    setState(() {
      _redo.add(List<SketchStroke>.of(_strokes));
      _strokes
        ..clear()
        ..addAll(_undo.removeLast());
      _revision++;
    });
  }

  void _redoStroke() {
    if (_redo.isEmpty) return;
    setState(() {
      _undo.add(List<SketchStroke>.of(_strokes));
      _strokes
        ..clear()
        ..addAll(_redo.removeLast());
      _revision++;
    });
  }

  Future<void> _clearCanvas() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Bersihkan kanvas?',
      message: 'Semua garis pada coretan ini akan dihapus.',
      confirmLabel: 'Bersihkan',
      variant: ConfirmationVariant.destructive,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _pushHistory();
      _strokes.clear();
      _revision++;
    });
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await ConfirmationDialog.show(
      context,
      title: 'Tinggalkan coretan?',
      message: 'Perubahan belum disimpan.',
      confirmLabel: 'Buang',
      variant: ConfirmationVariant.destructive,
    );
    if (!discard || !mounted) return false;
    setState(() => _allowExit = true);
    return true;
  }

  Future<void> _close() async {
    if (!await _confirmDiscard()) return;
    if (!mounted) return;
    popOrGo(context, widget.returnTo ?? '/home');
  }

  /// Gallery icon: the canvas is replaced, never stacked (NAV-03).
  Future<void> _openGallery() async {
    if (!await _confirmDiscard()) return;
    if (!mounted) return;
    context.pushReplacement(_galleryLocation(widget.returnTo));
  }

  Future<void> _save(DoodleMode mode) async {
    if (_strokes.isEmpty || _saving != null) return;
    final lines = _strokes
        .map((stroke) => List<Offset>.of(stroke.points))
        .where((points) => points.isNotEmpty)
        .toList();
    setState(() => _saving = mode);
    try {
      await ref.read(doodlesProvider.notifier).save(lines: lines, mode: mode);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan coretan. Coba lagi.')),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = null;
      _allowExit = true;
    });
    // Registry: "Simpan pribadi/kirim commit → replace SC-28" — land in the
    // gallery, whose Back returns to the branch the canvas came from.
    context.pushReplacement(_galleryLocation(widget.returnTo));
  }

  Future<void> _startSharedCanvas() async {
    if (!await _confirmDiscard()) return;
    if (!mounted) return;
    // SC-31A is stretch and unimplemented in this build; the button is only
    // rendered when featureFlagsProvider.sharedCanvas is on, so there is no
    // dead CTA by default.
    context.push('/doodles/shared/start');
  }

  @override
  Widget build(BuildContext context) {
    final sharedCanvasEnabled = ref
        .watch(featureFlagsProvider)
        .sharedCanvas;
    final disabled = _saving != null;

    return PopScope<Object?>(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _committed) return;
        if (await _confirmDiscard() && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) popOrGo(context, widget.returnTo ?? '/home');
          });
        }
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.s,
                  DuodleTheme.s,
                  DuodleTheme.s,
                  DuodleTheme.xs,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: disabled ? null : _close,
                      icon: const Icon(
                        Icons.close,
                        size: 24,
                        color: DuodleTheme.ink,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Coretan',
                        style: DuodleTheme.h1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Galeri coretan',
                      onPressed: disabled ? null : _openGallery,
                      icon: const Icon(
                        Icons.photo_library_outlined,
                        size: 24,
                        color: DuodleTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Full-bleed paper surface.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.s,
                  DuodleTheme.pageMargin,
                  DuodleTheme.s,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: DuodleTheme.surface,
                    borderRadius: BorderRadius.circular(DuodleTheme.l),
                    border: Border.all(
                      color: DuodleTheme.outlineDecorative,
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DuodleTheme.l),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (event) =>
                              _onPointerDown(event, size),
                          onPointerMove: (event) =>
                              _onPointerMove(event, size),
                          onPointerUp: _onPointerEnd,
                          onPointerCancel: _onPointerEnd,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CustomPaint(
                                painter: SketchPainter(
                                  strokes: _strokes,
                                  band: true,
                                  revision: _revision,
                                ),
                              ),
                              if (_strokes.isEmpty)
                                IgnorePointer(
                                  child: Center(
                                    child: Text(
                                      'Coret di sini…',
                                      style: DuodleTheme.caption,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  // History + eraser row.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Urungkan',
                        onPressed: (_undo.isEmpty || disabled)
                            ? null
                            : _undoStroke,
                        icon: const Icon(Icons.undo, color: DuodleTheme.ink),
                      ),
                      IconButton(
                        tooltip: 'Ulangi',
                        onPressed: (_redo.isEmpty || disabled)
                            ? null
                            : _redoStroke,
                        icon: const Icon(Icons.redo, color: DuodleTheme.ink),
                      ),
                      IconButton(
                        tooltip: _erasing
                            ? 'Penghapus aktif'
                            : 'Penghapus',
                        isSelected: _erasing,
                        selectedIcon: const Icon(
                          Icons.auto_fix_normal,
                          color: DuodleTheme.primary,
                        ),
                        onPressed: disabled
                            ? null
                            : () => setState(() => _erasing = !_erasing),
                        icon: const Icon(
                          Icons.auto_fix_normal,
                          color: DuodleTheme.ink,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bersihkan kanvas',
                        onPressed: (_strokes.isEmpty || disabled)
                            ? null
                            : _clearCanvas,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: DuodleTheme.ink,
                        ),
                      ),
                    ],
                  ),
                  // Brushes: selection is a check ring + semantics, never
                  // color alone.
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DuodleTheme.pageMargin,
                    ),
                    child: Wrap(
                      spacing: DuodleTheme.xs,
                      runSpacing: DuodleTheme.xs,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (name, color) in _brushes)
                          _SwatchButton(
                            name: name,
                            color: color,
                            selected: !_erasing && _color == color,
                            enabled: !disabled,
                            onTap: () => setState(() {
                              _color = color;
                              _erasing = false;
                            }),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: DuodleTheme.xs),
                  // Width presets + the current choice as text.
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DuodleTheme.pageMargin,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Ukuran',
                          style: DuodleTheme.listSubtitle.copyWith(
                            color: DuodleTheme.ink,
                          ),
                        ),
                        const SizedBox(width: DuodleTheme.s),
                        for (final (name, width) in _widths)
                          _WidthButton(
                            name: name,
                            width: width,
                            selected: _width == width,
                            enabled: !disabled,
                            onTap: () => setState(() => _width = width),
                          ),
                        const SizedBox(width: DuodleTheme.s),
                        Expanded(
                          child: Text(
                            _widthLabel(),
                            style: DuodleTheme.listSubtitle,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.m,
                  DuodleTheme.pageMargin,
                  DuodleTheme.m,
                ),
                child: Column(
                  children: [
                    Text(
                      'Simpan: hanya untukmu. Kirim: juga terlihat oleh '
                      'pasanganmu.',
                      style: DuodleTheme.listSubtitle,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    Row(
                      children: [
                        Expanded(
                          child: DoodleButton(
                            label: 'Simpan',
                            icon: Icons.lock_outline,
                            variant: DoodleButtonVariant.secondary,
                            loading: _saving == DoodleMode.private,
                            // Empty canvas cannot be committed.
                            onPressed: (_strokes.isEmpty || disabled)
                                ? null
                                : () => _save(DoodleMode.private),
                          ),
                        ),
                        const SizedBox(width: DuodleTheme.m),
                        Expanded(
                          child: DoodleButton(
                            label: 'Kirim',
                            icon: Icons.send_outlined,
                            variant: DoodleButtonVariant.primary,
                            loading: _saving == DoodleMode.shared,
                            onPressed: (_strokes.isEmpty || disabled)
                                ? null
                                : () => _save(DoodleMode.shared),
                          ),
                        ),
                      ],
                    ),
                    if (sharedCanvasEnabled) ...[
                      const SizedBox(height: DuodleTheme.m),
                      DoodleButton(
                        label: 'Bersama',
                        icon: Icons.people_outline,
                        variant: DoodleButtonVariant.text,
                        expanded: true,
                        onPressed: disabled ? null : _startSharedCanvas,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _widthLabel() {
    for (final (name, width) in _widths) {
      if (width == _width) return name;
    }
    return '';
  }
}

class _SwatchButton extends StatelessWidget {
  const _SwatchButton({
    required this.name,
    required this.color,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Warna $name${selected ? ', dipilih' : ''}',
      child: Tooltip(
        message: name,
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: DuodleTheme.minTouchTarget,
            height: DuodleTheme.minTouchTarget,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? DuodleTheme.primary : DuodleTheme.line,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check,
                        size: 18,
                        color: DuodleTheme.onPrimary,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WidthButton extends StatelessWidget {
  const _WidthButton({
    required this.name,
    required this.width,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String name;
  final double width;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Ukuran $name${selected ? ', dipilih' : ''}',
      child: Tooltip(
        message: name,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: DuodleTheme.surface,
              borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
              border: Border.all(
                color: selected ? DuodleTheme.primary : DuodleTheme.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Center(
              child: Container(
                width: 6 + width * 900,
                height: 6 + width * 900,
                decoration: const BoxDecoration(
                  color: DuodleTheme.ink,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── SC-28 · DS-14 — gallery ──────────────────────────────────────────────────

/// Grid of saved coretan with Semua / Terkirim / Pribadi filters.
///
/// Visibility is enforced by `doodlesProvider` (FR-27): shared items of both
/// members plus the author's own private items — the partner's private doodles
/// are never listed here.
class DoodleGalleryScreen extends ConsumerWidget {
  const DoodleGalleryScreen({super.key, this.returnTo});

  final String? returnTo;

  /// Client-side mirror of `DoodleFilter` (all / sent / personal) over the
  /// already-authorized list the provider exposes.
  static List<Doodle> _apply(
    List<Doodle> doodles,
    GalleryFilter filter,
    String? userId,
  ) {
    return switch (filter) {
      GalleryFilter.all => doodles,
      GalleryFilter.sent => doodles
          .where((d) => d.mode == DoodleMode.shared && d.authorId == userId)
          .toList(),
      GalleryFilter.personal => doodles
          .where((d) => d.mode == DoodleMode.private && d.authorId == userId)
          .toList(),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final doodles = ref.watch(doodlesProvider);
    final filter = ref.watch(galleryFilterProvider);
    final userId = session.user?.id;
    final visible = _apply(doodles, filter, userId);
    final ownPrivate = doodles
        .where((d) => d.mode == DoodleMode.private && d.authorId == userId)
        .length;

    void openCanvas() => context.pushReplacement(_canvasLocation(returnTo));

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                    tooltip: 'Kembali',
                    onPressed: () => popOrGo(context, returnTo ?? '/home'),
                    icon: const Icon(
                      Icons.arrow_back,
                      size: 24,
                      color: DuodleTheme.ink,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Galeri coretan',
                          style: DuodleTheme.h1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (doodles.isNotEmpty)
                          Text(
                            '${doodles.length} coretan · $ownPrivate untuk '
                            'sendiri',
                            style: DuodleTheme.caption,
                          ),
                      ],
                    ),
                  ),
                  // Pencil replaces this route with the canvas so the stack
                  // never becomes gallery → canvas → gallery (NAV-03).
                  Tooltip(
                    message: 'Mulai menggambar',
                    child: FilledButton(
                      onPressed: openCanvas,
                      style: FilledButton.styleFrom(
                        backgroundColor: DuodleTheme.primary,
                        foregroundColor: DuodleTheme.onPrimary,
                        minimumSize: const Size(
                          DuodleTheme.minTouchTarget,
                          DuodleTheme.minTouchTarget,
                        ),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(DuodleTheme.m),
                        ),
                      ),
                      child: const Icon(Icons.edit_outlined, size: 24),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.s,
              ),
              child: Material(
                color: Colors.transparent,
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'Semua',
                      icon: Icons.grid_view_rounded,
                      selected: filter == GalleryFilter.all,
                      onTap: () => ref
                          .read(galleryFilterProvider.notifier)
                          .state = GalleryFilter.all,
                    ),
                    const SizedBox(width: DuodleTheme.xs),
                    _FilterPill(
                      label: 'Terkirim',
                      icon: Icons.check_circle_outline,
                      selected: filter == GalleryFilter.sent,
                      onTap: () => ref
                          .read(galleryFilterProvider.notifier)
                          .state = GalleryFilter.sent,
                    ),
                    const SizedBox(width: DuodleTheme.xs),
                    _FilterPill(
                      label: 'Pribadi',
                      icon: Icons.lock_outline,
                      selected: filter == GalleryFilter.personal,
                      onTap: () => ref
                          .read(galleryFilterProvider.notifier)
                          .state = GalleryFilter.personal,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: switch (visible.isEmpty) {
                // Nothing saved at all → one CTA, which replaces this screen.
                true when doodles.isEmpty => EmptyState(
                  icon: Icons.gesture_rounded,
                  title: 'Belum ada coretan',
                  message: 'Coretan yang kamu simpan akan muncul di sini.',
                  ctaLabel: 'Mulai menggambar',
                  onCta: openCanvas,
                ),
                // Filter has no matches but the gallery is not empty → no CTA.
                true => EmptyState(
                  icon: Icons.filter_alt_outlined,
                  title: 'Tidak ada di filter ini',
                  message: filter == GalleryFilter.sent
                      ? 'Kamu belum mengirim coretan ke pasanganmu.'
                      : 'Kamu belum menyimpan coretan pribadi.',
                ),
                false => GridView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    DuodleTheme.pageMargin,
                    DuodleTheme.s,
                    DuodleTheme.pageMargin,
                    DuodleTheme.xxl,
                  ),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: DuodleTheme.m,
                        crossAxisSpacing: DuodleTheme.m,
                        childAspectRatio: 0.68,
                      ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final doodle = visible[index];
                    return _DoodleCard(
                      doodle: doodle,
                      mine: doodle.authorId == userId,
                      onTap: () => context.push('/doodles/${doodle.id}'),
                    );
                  },
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Selected = check glyph + border + semantics, never color alone.
    return Semantics(
      button: true,
      selected: selected,
      label: 'Filter $label${selected ? ', aktif' : ''}',
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          height: DuodleTheme.minTouchTarget,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DuodleTheme.m,
                vertical: DuodleTheme.xs,
              ),
              decoration: BoxDecoration(
                color: selected ? DuodleTheme.vanilla : DuodleTheme.surface,
                borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
                border: Border.all(
                  color: selected
                      ? DuodleTheme.primary
                      : DuodleTheme.outlineDecorative,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected)
                    const Icon(
                      Icons.check,
                      size: 14,
                      color: DuodleTheme.primary,
                    ),
                  if (selected) const SizedBox(width: DuodleTheme.xs),
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? DuodleTheme.primary : DuodleTheme.inkMuted,
                  ),
                  const SizedBox(width: DuodleTheme.xs),
                  Text(
                    label,
                    style: DuodleTheme.listTitle.copyWith(
                      fontSize: 13,
                      color: selected ? DuodleTheme.primary : DuodleTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DoodleCard extends StatelessWidget {
  const _DoodleCard({
    required this.doodle,
    required this.mine,
    required this.onTap,
  });

  final Doodle doodle;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.all(DuodleTheme.s),
      semanticLabel:
          'Coretan ${doodle.authorName}, ${dateLabel(doodle.createdAt)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DuodleTheme.m),
              child: CustomPaint(
                painter: SketchPainter(
                  strokes: _strokesOf(doodle),
                  background: DuodleTheme.sheet,
                ),
              ),
            ),
          ),
          const SizedBox(height: DuodleTheme.s),
          Row(
            children: [
              Expanded(
                child: Text(
                  mine ? 'Kamu' : doodle.authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DuodleTheme.listTitle,
                ),
              ),
              const SizedBox(width: DuodleTheme.xs),
              Text(
                dayMonthLabel(doodle.createdAt),
                style: DuodleTheme.listSubtitle,
              ),
            ],
          ),
          const SizedBox(height: 2),
          _ModeBadge(doodle: doodle, mine: mine),
        ],
      ),
    );
  }
}

/// Persisted geometry carries no color or width, so saved work renders in ink
/// at the default thickness (see the stroke-format note in the report).
List<SketchStroke> _strokesOf(Doodle doodle) => [
  for (final line in doodle.lines)
    if (line.isNotEmpty) SketchStroke(points: line),
];

class _ModeBadge extends StatelessWidget {
  const _ModeBadge({required this.doodle, required this.mine});

  final Doodle doodle;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final shared = doodle.mode == DoodleMode.shared;
    return Row(
      children: [
        Icon(
          shared ? Icons.check_circle_outline : Icons.lock_outline,
          size: 16,
          color: shared ? DuodleTheme.success : DuodleTheme.inkMuted,
        ),
        const SizedBox(width: DuodleTheme.xs),
        Expanded(
          child: Text(
            shared ? 'Terkirim' : (mine ? 'Pribadi · kamu' : 'Pribadi'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DuodleTheme.listSubtitle.copyWith(
              color: shared ? DuodleTheme.success : DuodleTheme.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

// ── SC-30 — detail ───────────────────────────────────────────────────────────

/// One saved coretan with author, date and mode. Only the author gets the
/// overflow menu with "Hapus coretan". A private id opened by the partner (or
/// a deleted / foreign id) renders the generic unavailable state, which never
/// confirms that the object exists (FR-27 / NAV-12).
class DoodleDetailScreen extends ConsumerWidget {
  const DoodleDetailScreen({super.key, required this.doodleId});

  final String doodleId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Doodle doodle) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Hapus coretan?',
      message: 'Coretan ini akan hilang dari galeri dan tidak dapat '
          'dikembalikan.',
      confirmLabel: 'Hapus',
      variant: ConfirmationVariant.destructive,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(doodlesProvider.notifier).delete(doodle.id);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus coretan. Coba lagi.')),
      );
      return;
    }
    if (!context.mounted) return;
    popOrGo(context, '/doodles');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    // The provider list is already authorization-filtered, so a miss here
    // means "does not exist for you" without distinguishing why.
    final doodle = ref
        .watch(doodlesProvider)
        .where((d) => d.id == doodleId)
        .firstOrNull;

    if (doodle == null) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.s,
                  DuodleTheme.s,
                  DuodleTheme.pageMargin,
                  0,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => popOrGo(context, '/doodles'),
                      icon: const Icon(
                        Icons.arrow_back,
                        size: 24,
                        color: DuodleTheme.ink,
                      ),
                    ),
                    Expanded(
                      child: Text('Coretan', style: DuodleTheme.h1),
                    ),
                  ],
                ),
              ),
              const Expanded(
                child: EmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'Coretan tidak tersedia',
                  message: 'Coretan ini mungkin sudah dihapus, atau bukan '
                      'milikmu.',
                ),
              ),
            ],
          ),
        ),
      );
    }

    final mine = doodle.authorId == user?.id;
    final shared = doodle.mode == DoodleMode.shared;
    final partner = session.couple?.partnerName;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.s,
                DuodleTheme.s,
                DuodleTheme.s,
                DuodleTheme.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed: () => popOrGo(context, '/doodles'),
                    icon: const Icon(
                      Icons.arrow_back,
                      size: 24,
                      color: DuodleTheme.ink,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Coretan',
                      style: DuodleTheme.h1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (mine)
                    PopupMenuButton<String>(
                      tooltip: 'Opsi coretan',
                      icon: const Icon(
                        Icons.more_vert,
                        size: 24,
                        color: DuodleTheme.ink,
                      ),
                      onSelected: (value) {
                        if (value == 'delete') _delete(context, ref, doodle);
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: DuodleTheme.error,
                              ),
                              SizedBox(width: DuodleTheme.m),
                              Text(
                                'Hapus coretan',
                                style: TextStyle(color: DuodleTheme.error),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.s,
                  DuodleTheme.pageMargin,
                  DuodleTheme.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: DuodleTheme.surface,
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.cardRadius,
                        ),
                        border: Border.all(
                          color: DuodleTheme.outlineDecorative,
                          width: 1.5,
                        ),
                      ),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            DuodleTheme.cardRadius,
                          ),
                          child: CustomPaint(
                            painter: SketchPainter(strokes: _strokesOf(doodle)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.l),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            mine ? 'Kamu' : doodle.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DuodleTheme.title,
                          ),
                        ),
                        Text(
                          '${dateLabel(doodle.createdAt)} · '
                          '${timeLabel(doodle.createdAt)}',
                          style: DuodleTheme.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: DuodleTheme.s),
                    _ModeBadge(doodle: doodle, mine: mine),
                    const SizedBox(height: DuodleTheme.s),
                    Text(
                      shared
                          ? partner == null
                                ? 'Coretan ini juga terlihat oleh pasanganmu.'
                                : 'Coretan ini juga terlihat oleh $partner.'
                          : 'Hanya kamu yang bisa melihat coretan ini.',
                      style: DuodleTheme.body.copyWith(
                        color: DuodleTheme.inkMuted,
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
}
