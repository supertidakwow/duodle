import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';
import 'game_shared.dart';

class _BoardSnapshot {
  const _BoardSnapshot({
    required this.hEdges,
    required this.vEdges,
    required this.boxes,
    required this.currentPlayer,
    required this.statusNote,
  });

  final List<int?> hEdges;
  final List<int?> vEdges;
  final List<int?> boxes;
  final int currentPlayer;
  final String? statusNote;
}

/// Titik & Kotak: classic notebook ink Dots & Boxes on warm paper.
class TitikKotakScreen extends ConsumerStatefulWidget {
  const TitikKotakScreen({super.key});

  @override
  ConsumerState<TitikKotakScreen> createState() => _TitikKotakScreenState();
}

class _TitikKotakScreenState extends ConsumerState<TitikKotakScreen> {
  int _size = 3; // 3x3 boxes (4x4 dots) or 4x4 boxes (5x5 dots)
  late List<int?> _hEdges;
  late List<int?> _vEdges;
  late List<int?> _boxes;
  int _currentPlayer = 0; // 0 = user, 1 = partner
  String? _statusNote;
  final List<_BoardSnapshot> _undo = [];

  @override
  void initState() {
    super.initState();
    _reset(_size);
  }

  void _reset(int size) {
    _size = size;
    _hEdges = List<int?>.filled((size + 1) * size, null);
    _vEdges = List<int?>.filled(size * (size + 1), null);
    _boxes = List<int?>.filled(size * size, null);
    _currentPlayer = 0;
    _statusNote = null;
    _undo.clear();
  }

  int _hIndex(int r, int c) => r * _size + c;
  int _vIndex(int r, int c) => r * (_size + 1) + c;
  int _boxIndex(int r, int c) => r * _size + c;

  bool _claimEdge({required bool horizontal, required int index}) {
    final target = horizontal ? _hEdges : _vEdges;
    if (index < 0 || index >= target.length || target[index] != null) {
      return false;
    }

    _undo.add(
      _BoardSnapshot(
        hEdges: List<int?>.of(_hEdges),
        vEdges: List<int?>.of(_vEdges),
        boxes: List<int?>.of(_boxes),
        currentPlayer: _currentPlayer,
        statusNote: _statusNote,
      ),
    );

    target[index] = _currentPlayer;
    var captured = 0;
    for (var r = 0; r < _size; r++) {
      for (var c = 0; c < _size; c++) {
        final b = _boxIndex(r, c);
        if (_boxes[b] != null) continue;
        final closed =
            _hEdges[_hIndex(r, c)] != null &&
            _hEdges[_hIndex(r + 1, c)] != null &&
            _vEdges[_vIndex(r, c)] != null &&
            _vEdges[_vIndex(r, c + 1)] != null;
        if (closed) {
          _boxes[b] = _currentPlayer;
          captured++;
        }
      }
    }

    setState(() {
      if (captured > 0) {
        _statusNote = 'Dapat kotak! Main lagi';
      } else {
        _currentPlayer = 1 - _currentPlayer;
        _statusNote = null;
      }
    });
    return true;
  }

  void _undoMove() {
    if (_undo.isEmpty) return;
    final snap = _undo.removeLast();
    setState(() {
      _hEdges = snap.hEdges;
      _vEdges = snap.vEdges;
      _boxes = snap.boxes;
      _currentPlayer = snap.currentPlayer;
      _statusNote = snap.statusNote;
    });
  }

  void _handleBoardTap(Offset local, Size size) {
    final pad = _boardPadding(size);
    final step = _cellStep(size, pad);
    if (step <= 0) return;
    final threshold = step * 0.38;

    bool bestHorizontal = true;
    int bestIndex = -1;
    var bestDist = threshold;

    for (var r = 0; r <= _size; r++) {
      for (var c = 0; c < _size; c++) {
        final idx = _hIndex(r, c);
        if (_hEdges[idx] != null) continue;
        final mid = Offset(pad + (c + 0.5) * step, pad + r * step);
        final dist = (local - mid).distance;
        if (dist < bestDist) {
          bestDist = dist;
          bestHorizontal = true;
          bestIndex = idx;
        }
      }
    }
    for (var r = 0; r < _size; r++) {
      for (var c = 0; c <= _size; c++) {
        final idx = _vIndex(r, c);
        if (_vEdges[idx] != null) continue;
        final mid = Offset(pad + c * step, pad + (r + 0.5) * step);
        final dist = (local - mid).distance;
        if (dist < bestDist) {
          bestDist = dist;
          bestHorizontal = false;
          bestIndex = idx;
        }
      }
    }

    if (bestIndex != -1) {
      _claimEdge(horizontal: bestHorizontal, index: bestIndex);
    }
  }

  double _boardPadding(Size size) => math.min(size.width, size.height) * 0.1;
  double _cellStep(Size size, double pad) =>
      (math.min(size.width, size.height) - pad * 2) / _size;

  String _initialOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null || !session.isPaired) {
      return const UnpairedGameScaffold(title: 'Titik & Kotak');
    }

    final myName = user.displayName;
    final partnerName = couple.partnerName ?? 'Pasangan';
    final p0Score = _boxes.where((b) => b == 0).length;
    final p1Score = _boxes.where((b) => b == 1).length;
    final finished = _boxes.every((b) => b != null);
    final myInitial = _initialOf(myName);
    final partnerInitial = _initialOf(partnerName);

    String winnerText() {
      if (p0Score > p1Score) return '$myName menang!';
      if (p1Score > p0Score) return '$partnerName menang!';
      return 'Seri! Kompak banget!';
    }

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/us/games'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Titik & Kotak'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            PaperCard(
              padding: const EdgeInsets.all(DuodleTheme.m),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _PlayerScore(
                          name: myName,
                          initial: myInitial,
                          score: p0Score,
                          accent: DuodleTheme.primary,
                          tint: DuodleTheme.blush,
                          active: !finished && _currentPlayer == 0,
                        ),
                      ),
                      const SizedBox(width: DuodleTheme.s),
                      Expanded(
                        child: _PlayerScore(
                          name: partnerName,
                          initial: partnerInitial,
                          score: p1Score,
                          accent: DuodleTheme.leafDark,
                          tint: DuodleTheme.sage,
                          active: !finished && _currentPlayer == 1,
                        ),
                      ),
                    ],
                  ),
                  if (!finished && _statusNote != null) ...[
                    const SizedBox(height: DuodleTheme.s),
                    Text(
                      _statusNote!,
                      style: DuodleTheme.caption.copyWith(
                        color: DuodleTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: DuodleTheme.m),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DuodleTheme.s,
              runSpacing: DuodleTheme.xs,
              children: [
                Wrap(
                  spacing: DuodleTheme.s,
                  children: [
                    for (final n in [3, 4])
                      ChoiceChip(
                        label: Text('$n×$n'),
                        selected: _size == n,
                        onSelected: (_) => setState(() => _reset(n)),
                      ),
                  ],
                ),
                Wrap(
                  spacing: DuodleTheme.xs,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _undo.isEmpty ? null : _undoMove,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: const Text('Urungkan'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _reset(_size)),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Main lagi'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.m),
            if (finished) ...[
              PaperCard(
                variant: PaperCardVariant.note,
                padding: const EdgeInsets.all(DuodleTheme.l),
                child: Column(
                  children: [
                    Text(
                      winnerText(),
                      style: DuodleTheme.h2,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      '$p0Score – $p1Score kotak',
                      style: DuodleTheme.body.copyWith(color: DuodleTheme.muted),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    DoodleButton(
                      label: 'Main lagi',
                      expanded: true,
                      onPressed: () => setState(() => _reset(_size)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DuodleTheme.m),
            ],
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: DuodleTheme.sheet,
                  borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                  border: Border.all(color: DuodleTheme.line, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    DuodleTheme.cardRadius - 1,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boardSize = constraints.biggest;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) =>
                            _handleBoardTap(details.localPosition, boardSize),
                        child: CustomPaint(
                          painter: _DotsBoxesPainter(
                            sizeGrid: _size,
                            hEdges: _hEdges,
                            vEdges: _vEdges,
                            boxes: _boxes,
                            p0Initial: myInitial,
                            p1Initial: partnerInitial,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: DuodleTheme.s),
            Text(
              'Ketuk garis di antara dua titik untuk menggambar. Tutup kotak untuk dapat giliran lagi!',
              style: DuodleTheme.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerScore extends StatelessWidget {
  const _PlayerScore({
    required this.name,
    required this.initial,
    required this.score,
    required this.accent,
    required this.tint,
    required this.active,
  });

  final String name;
  final String initial;
  final int score;
  final Color accent;
  final Color tint;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.s),
      decoration: BoxDecoration(
        color: active ? tint : DuodleTheme.vanilla,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
        border: Border.all(
          color: active ? accent : DuodleTheme.line,
          width: active ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: DuodleTheme.surface,
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: DuodleTheme.title.copyWith(color: accent),
            ),
          ),
          const SizedBox(width: DuodleTheme.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: DuodleTheme.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$score kotak',
                  style: DuodleTheme.title.copyWith(color: DuodleTheme.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DotsBoxesPainter extends CustomPainter {
  const _DotsBoxesPainter({
    required this.sizeGrid,
    required this.hEdges,
    required this.vEdges,
    required this.boxes,
    required this.p0Initial,
    required this.p1Initial,
  });

  final int sizeGrid;
  final List<int?> hEdges;
  final List<int?> vEdges;
  final List<int?> boxes;
  final String p0Initial;
  final String p1Initial;

  Color _ownerColor(int owner) =>
      owner == 0 ? DuodleTheme.primary : DuodleTheme.leafDark;

  Color _ownerFill(int owner) =>
      owner == 0 ? DuodleTheme.blush : DuodleTheme.sage;

  void _drawWobblyEdge(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint,
    int seed,
  ) {
    final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
    final dir = (seed % 2 == 0 ? 1.0 : -1.0);
    final amp = 1.6 + (seed % 3) * 0.7;
    final horizontal = (start.dy - end.dy).abs() < 0.5;
    final control = horizontal
        ? Offset(mid.dx, mid.dy + dir * amp)
        : Offset(mid.dx + dir * amp, mid.dy);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pad = math.min(size.width, size.height) * 0.1;
    final step = (math.min(size.width, size.height) - pad * 2) / sizeGrid;
    final guidePaint = Paint()
      ..color = DuodleTheme.line.withValues(alpha: 0.65)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    // Captured boxes first.
    for (var r = 0; r < sizeGrid; r++) {
      for (var c = 0; c < sizeGrid; c++) {
        final owner = boxes[r * sizeGrid + c];
        if (owner == null) continue;
        final rect = Rect.fromLTWH(
          pad + c * step + 3,
          pad + r * step + 3,
          step - 6,
          step - 6,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()..color = _ownerFill(owner),
        );
        final painter = TextPainter(
          text: TextSpan(
            text: owner == 0 ? p0Initial : p1Initial,
            style: TextStyle(
              fontFamily: DuodleTheme.fontDisplay,
              fontSize: step * 0.42,
              color: _ownerColor(owner),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          rect.center - Offset(painter.width / 2, painter.height / 2),
        );
      }
    }

    // Horizontal edges.
    for (var r = 0; r <= sizeGrid; r++) {
      for (var c = 0; c < sizeGrid; c++) {
        final idx = r * sizeGrid + c;
        final start = Offset(pad + c * step, pad + r * step);
        final end = Offset(pad + (c + 1) * step, pad + r * step);
        final owner = hEdges[idx];
        if (owner == null) {
          canvas.drawLine(start, end, guidePaint);
        } else {
          final paint = Paint()
            ..color = _ownerColor(owner)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke;
          _drawWobblyEdge(canvas, start, end, paint, idx + 3);
        }
      }
    }

    // Vertical edges.
    for (var r = 0; r < sizeGrid; r++) {
      for (var c = 0; c <= sizeGrid; c++) {
        final idx = r * (sizeGrid + 1) + c;
        final start = Offset(pad + c * step, pad + r * step);
        final end = Offset(pad + c * step, pad + (r + 1) * step);
        final owner = vEdges[idx];
        if (owner == null) {
          canvas.drawLine(start, end, guidePaint);
        } else {
          final paint = Paint()
            ..color = _ownerColor(owner)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke;
          _drawWobblyEdge(canvas, start, end, paint, idx + 11);
        }
      }
    }

    // Coffee-ink dots on top.
    final dotPaint = Paint()..color = DuodleTheme.ink;
    for (var r = 0; r <= sizeGrid; r++) {
      for (var c = 0; c <= sizeGrid; c++) {
        canvas.drawCircle(Offset(pad + c * step, pad + r * step), 5.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotsBoxesPainter oldDelegate) => true;
}
