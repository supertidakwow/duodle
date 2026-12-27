import 'package:material_ui/material_ui.dart';

import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

class Notebook extends StatelessWidget {
  const Notebook({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 240,
      height: 180,
      child: CustomPaint(painter: _NotebookPainter()),
    ),
  );
}

class _NotebookPainter extends CustomPainter {
  _NotebookPainter() : dark = AppColors.isDark;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 240, size.height / 180);
    final paint = Paint()..isAntiAlias = true;
    final book = RRect.fromRectAndRadius(
      const Rect.fromLTWH(20, 15, 170, 132),
      const Radius.circular(9),
    );
    canvas.drawRRect(book, paint..color = sheet);
    canvas.drawRRect(
      book,
      paint
        ..color = clay
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawLine(
      const Offset(32, 15),
      const Offset(32, 147),
      paint..strokeWidth = 3,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(43, 34 + i * 12),
        Offset(i.isEven ? 160 : 142, 34 + i * 12),
        paint
          ..color = line
          ..strokeWidth = 5,
      );
    }
    canvas.save();
    canvas.translate(116, 68);
    canvas.rotate(0.09);
    final envelope = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 108, 72),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      envelope,
      paint
        ..style = PaintingStyle.fill
        ..color = blush,
    );
    canvas.drawRRect(
      envelope,
      paint
        ..style = PaintingStyle.stroke
        ..color = clay
        ..strokeWidth = 1.5,
    );
    canvas.drawRect(const Rect.fromLTWH(46, 29, 17, 12), paint);
    canvas.drawPath(
      Path()
        ..moveTo(46, 29)
        ..lineTo(54.5, 36)
        ..lineTo(63, 29),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NotebookPainter oldDelegate) => oldDelegate.dark != dark;
}
