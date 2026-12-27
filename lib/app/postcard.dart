import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

/// Original stationery illustration, drawn at a fixed aspect ratio.
class Postcard extends StatelessWidget {
  const Postcard({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 1.75,
      child: CustomPaint(painter: _PostcardPainter()),
    ),
  );
}

class _PostcardPainter extends CustomPainter {
  _PostcardPainter() : dark = AppColors.isDark;
  final bool dark;

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 350, s.height / 200);
    final p = Paint()..isAntiAlias = true;
    void shape(Path path, Color fill) {
      c.drawPath(
        path,
        p
          ..style = PaintingStyle.fill
          ..color = fill,
      );
    }

    void pen(Path path, [Color? color, double width = 1.6]) {
      c.drawPath(
        path,
        p
          ..style = PaintingStyle.stroke
          ..color = color ?? ink
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      p.style = PaintingStyle.fill;
    }

    void rect(double x, double y, double w, double h, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = color);
    void circle(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, p..color = color);
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTWH(17, 24, 316, 155),
      const Radius.circular(3),
    );
    c.save();
    c.translate(173, 100);
    c.rotate(-0.055);
    c.translate(-173, -100);
    c.drawRRect(card.shift(const Offset(2, 4)), p..color = line);
    c.drawRRect(card, p..color = sheet);
    c.drawRRect(
      card,
      p
        ..style = PaintingStyle.stroke
        ..color = ink
        ..strokeWidth = 1.2,
    );
    p.style = PaintingStyle.fill;
    c.save();
    c.clipRect(const Rect.fromLTWH(18, 25, 314, 6));
    for (int i = 0; i < 40; i++) {
      final x = i * 12.0;
      shape(
        Path()
          ..moveTo(x, 25)
          ..relativeLineTo(6, 0)
          ..relativeLineTo(-4, 7)
          ..relativeLineTo(-6, 0)
          ..close(),
        i.isEven ? clay : sage,
      );
    }
    c.restore();
    rect(31, 43, 167, 119, DuodleTheme.postcardInner1);
    c.save();
    c.clipRect(const Rect.fromLTWH(36, 48, 157, 109));
    rect(36, 48, 157, 109, DuodleTheme.postcardInner2);
    circle(145, 75, 16, honey);
    shape(
      Path()
        ..moveTo(30, 115)
        ..quadraticBezierTo(77, 57, 111, 93)
        ..quadraticBezierTo(165, 121, 202, 86)
        ..lineTo(202, 163)
        ..lineTo(30, 163)
        ..close(),
      sage,
    );
    shape(
      Path()
        ..moveTo(29, 141)
        ..quadraticBezierTo(95, 87, 137, 119)
        ..quadraticBezierTo(175, 137, 205, 113)
        ..lineTo(205, 163)
        ..lineTo(29, 163)
        ..close(),
      DuodleTheme.sageDark,
    );
    shape(
      Path()
        ..moveTo(25, 164)
        ..quadraticBezierTo(77, 115, 125, 139)
        ..quadraticBezierTo(161, 155, 203, 134)
        ..lineTo(203, 165)
        ..close(),
      DuodleTheme.forestDark,
    );
    rect(78, 104, 22, 17, sheet);
    shape(
      Path()
        ..moveTo(74, 105)
        ..lineTo(87, 90)
        ..lineTo(104, 104)
        ..close(),
      clay,
    );
    rect(87, 112, 5, 9, ink);
    for (final x in [61.0, 68.0, 170.0]) {
      pen(
        Path()
          ..moveTo(x, 77)
          ..relativeQuadraticBezierTo(2, -1, 4, 2)
          ..relativeQuadraticBezierTo(1, -4, 4, -4),
        muted,
        1,
      );
    }
    c.restore();
    pen(
      Path()
        ..moveTo(210, 47)
        ..lineTo(210, 158),
      line,
      1,
    );
    rect(278, 43, 40, 46, blush);
    rect(282, 47, 32, 38, sheet);
    rect(284, 49, 28, 34, blush);
    for (int i = 0; i < 7; i++) {
      circle(278, 46 + i * 6, 1.6, sheet);
      circle(318, 46 + i * 6, 1.6, sheet);
    }
    for (int i = 0; i < 6; i++) {
      double a = i * math.pi / 3;
      circle(298 + math.cos(a) * 5, 65 + math.sin(a) * 5, 3.8, sheet);
    }
    circle(298, 65, 3, clay);
    for (int i = 0; i < 3; i++) {
      double y = 103 + i * 15;
      pen(
        Path()
          ..moveTo(223, y)
          ..lineTo(309, y + 1),
        line,
        1.4,
      );
    }
    c.drawCircle(
      const Offset(274, 84),
      15,
      p
        ..style = PaintingStyle.stroke
        ..color = muted
        ..strokeWidth = 1,
    );
    c.drawCircle(const Offset(274, 84), 12, p);
    p.style = PaintingStyle.fill;
    for (int i = 0; i < 3; i++) {
      double y = 78 + i * 5;
      pen(
        Path()
          ..moveTo(236, y)
          ..cubicTo(244, y - 7, 251, y + 5, 262, y),
        muted,
        1,
      );
    }
    c.restore();
    shape(
      Path()
        ..moveTo(119, 16)
        ..lineTo(186, 10)
        ..lineTo(184, 26)
        ..lineTo(121, 32)
        ..close(),
      honey.withValues(alpha: 0.82),
    );
  }

  @override
  bool shouldRepaint(_PostcardPainter oldDelegate) => oldDelegate.dark != dark;
}
