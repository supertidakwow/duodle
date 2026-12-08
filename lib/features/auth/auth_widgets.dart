import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Google mark per DS-02 "OAuth Google": simple 4-color G drawn with paths
/// (decorative — the label carries the meaning).
class AuthGoogleMark extends StatelessWidget {
  const AuthGoogleMark({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CustomPaint(painter: _AuthGoogleMarkPainter()),
      ),
    );
  }
}

class _AuthGoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 18;
    Color c(String hex) => Color(int.parse('FF$hex', radix: 16));
    void blob(String hex, List<Offset> pts) {
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = c(hex));
    }

    // Blue arm
    blob('4285F4', [
      Offset(17 * s, 9.2 * s),
      Offset(17 * s, 5.6 * s),
      Offset(14.4 * s, 8.2 * s),
      Offset(17 * s, 9.2 * s),
    ]);
    // Green arm
    blob('34A853', [
      Offset(14.4 * s, 8.2 * s),
      Offset(14.4 * s, 8.4 * s),
      Offset(17 * s, 5.6 * s),
      Offset(14.5 * s, 3.5 * s),
      Offset(9 * s, 9 * s),
    ]);
    // Yellow arm
    blob('FBBC05', [
      Offset(3.5 * s, 12.5 * s),
      Offset(5.6 * s, 14.5 * s),
      Offset(9 * s, 9 * s),
      Offset(14.5 * s, 3.5 * s),
      Offset(12.5 * s, 2.6 * s),
    ]);
    // Red arm
    blob('EA4335', [
      Offset(9 * s, 9 * s),
      Offset(5.6 * s, 14.5 * s),
      Offset(12.5 * s, 15.4 * s),
      Offset(14.4 * s, 8.4 * s),
    ]);
    // Blue cap
    canvas.drawCircle(
      Offset(9 * s, 9 * s),
      4.4 * s,
      Paint()..color = c('4285F4'),
    );
    // White inner notch to suggest the G opening
    canvas.drawArc(
      Rect.fromCircle(center: Offset(9 * s, 9 * s), radius: 6.8 * s),
      -0.55,
      1.15,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * s
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// DS-02 OAuth section: "atau" divider, "Lanjut dengan" caption and the
/// outlined Google pill. Google is not wired in v0.3, so tapping answers
/// honestly instead of failing silently (PRD-Design §6.1 audit: no Apple).
class AuthOAuthSection extends StatelessWidget {
  const AuthOAuthSection({super.key, required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Divider(color: DuodleTheme.outlineDecorative),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DuodleTheme.l,
              ),
              child: Text(
                'atau',
                style: DuodleTheme.caption.copyWith(
                  color: DuodleTheme.inkMuted,
                ),
              ),
            ),
            const Expanded(
              child: Divider(color: DuodleTheme.outlineDecorative),
            ),
          ],
        ),
        const SizedBox(height: DuodleTheme.l),
        Text(
          'Lanjut dengan',
          style: DuodleTheme.listSubtitle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: DuodleTheme.s),
        OutlinedButton(
          onPressed: busy
              ? null
              : () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Masuk dengan Google belum tersedia di build ini.',
                      ),
                    ),
                  );
                },
          style: OutlinedButton.styleFrom(
            foregroundColor: DuodleTheme.primary,
            side: const BorderSide(color: DuodleTheme.primary),
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            textStyle: const TextStyle(
              fontFamily: DuodleTheme.fontBody,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AuthGoogleMark(),
              SizedBox(width: DuodleTheme.s),
              Text('Google'),
            ],
          ),
        ),
      ],
    );
  }
}
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Email wajib diisi.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Format email belum benar.';
  }
  return null;
}

/// Inline failure message: icon + text (never color alone, DG-06) in the
/// system monospace face reserved for error/security copy (§4.2).
class AuthInlineError extends StatelessWidget {
  const AuthInlineError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 20, color: DuodleTheme.error),
        const SizedBox(width: DuodleTheme.s),
        Expanded(
          child: Text(
            message,
            style: DuodleTheme.mono.copyWith(color: DuodleTheme.error),
          ),
        ),
      ],
    );
  }
}

/// Small paper notice for the guest surfaces (icon + title + monospace body).
class AuthNoticeCard extends StatelessWidget {
  const AuthNoticeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.tone,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.l),
      decoration: BoxDecoration(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        border: Border.all(color: DuodleTheme.outlineDecorative, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: tone),
          const SizedBox(width: DuodleTheme.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DuodleTheme.title.copyWith(color: tone)),
                const SizedBox(height: DuodleTheme.xs),
                Text(message, style: DuodleTheme.mono),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
