import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/widgets/doodle_button.dart';

/// SC-01 Onboarding (DS-01): one honest slide — no fake carousel indicator,
/// no dead demo entries. Mulai → daftar, Masuk → login, Privasi → dokumen.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: DuodleTheme.xl,
              vertical: DuodleTheme.xl,
            ),
            child: ConstrainedBox(
              // IntrinsicHeight gives the Column a bounded height so the
              // Spacers can flex within the viewport when content is short,
              // while the scroll view still grows when text scales up.
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(flex: 2),
                    // DS-01 illustration: notebook + envelope, flat shapes.
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 220,
                        height: 160,
                        child: CustomPaint(painter: _DoodleHeroPainter()),
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.xxl),
                    // Handwritten hero line (Display token, Gochi Hand).
                    Text(
                      'Satu ruang kecil,\ndua orang di dalamnya.',
                      textAlign: TextAlign.center,
                      style: DuodleTheme.display1.copyWith(
                        fontSize: 30,
                        height: 40 / 30,
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.xl),
                    Text(
                      'Surat, mood, dan coretan kalian — hanya untuk berdua. '
                      'Tanpa algoritma, tanpa skor hubungan.',
                      textAlign: TextAlign.center,
                      style: DuodleTheme.body.copyWith(
                        color: DuodleTheme.inkMuted,
                        height: 26 / 16,
                      ),
                    ),
                    const Spacer(flex: 3),
                    DoodleButton(
                      label: 'Mulai',
                      expanded: true,
                      onPressed: () => context.go('/auth/register'),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    DoodleButton(
                      label: 'Sudah punya akun? Masuk',
                      variant: DoodleButtonVariant.secondary,
                      expanded: true,
                      onPressed: () => context.go('/auth/login'),
                    ),
                    const SizedBox(height: DuodleTheme.l),
                    TextButton(
                      onPressed: () => context.push('/privacy-policy'),
                      child: const Text('Privasi & data kalian'),
                    ),
                    const SizedBox(height: DuodleTheme.s),
                    Text(
                      'Kami tidak pernah menjual data kalian.',
                      textAlign: TextAlign.center,
                      style: DuodleTheme.caption,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// DS-01 "Illustration": open notebook with ruled lines and an envelope in
/// front, drawn with flat token-colored shapes (no external asset).
class _DoodleHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final inkLine = Paint()
      ..color = DuodleTheme.outlineDecorative
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    // Notebook (left): surface cover with primary spine and ruled lines.
    final book = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16, 18, 130, 120),
      const Radius.circular(12),
    );
    canvas.drawRRect(book, Paint()..color = DuodleTheme.surface);
    canvas.drawRRect(book, Paint()..color = DuodleTheme.primary ..style = PaintingStyle.stroke ..strokeWidth = 1.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 18, 10, 120),
        const Radius.circular(12),
      ),
      Paint()..color = DuodleTheme.primary,
    );
    const lineX = 40.0;
    for (final (dy, w) in const [(0, 84), (1, 100), (2, 66), (3, 90)]) {
      final y = 46.0 + dy * 20;
      canvas.drawLine(
        Offset(lineX, y),
        Offset(lineX + w, y),
        inkLine,
      );
    }

    // Envelope (right): peach card with primary border and a folded flap.
    final envelope = RRect.fromRectAndRadius(
      const Rect.fromLTWH(96, 62, 110, 72),
      const Radius.circular(8),
    );
    canvas.drawRRect(envelope, Paint()..color = DuodleTheme.peach);
    canvas.drawRRect(
      envelope,
      Paint()
        ..color = DuodleTheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final flap = Path()
      ..moveTo(96, 62)
      ..lineTo(151, 102)
      ..lineTo(206, 62);
    canvas.drawPath(
      flap,
      Paint()
        ..color = DuodleTheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
