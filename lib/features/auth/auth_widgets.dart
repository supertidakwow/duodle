import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_env.dart';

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
    // Google "G": four-color ring (red top, yellow left, green bottom, blue
    // right) with the blue crossbar and the opening above it.
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final stroke = s * 0.20;
    final radius = (s - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const deg = 3.141592653589793 / 180;

    Paint paint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    // Canvas angles: 0 = 3 o'clock, clockwise. Gap sits at upper right.
    canvas.drawArc(rect, 225 * deg, 90 * deg, false, paint(const Color(0xFFEA4335))); // red
    canvas.drawArc(rect, 135 * deg, 90 * deg, false, paint(const Color(0xFFFBBC05))); // yellow
    canvas.drawArc(rect, 45 * deg, 90 * deg, false, paint(const Color(0xFF34A853)));  // green
    canvas.drawArc(rect, 0, 45 * deg, false, paint(const Color(0xFF4285F4)));         // blue

    // Blue crossbar from the center to the right edge of the ring.
    canvas.drawRect(
      Rect.fromLTRB(center.dx, center.dy - stroke / 2, center.dx + radius + stroke / 2, center.dy + stroke / 2),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Starts Supabase Google OAuth. Without credentials (demo/tests) it
/// answers honestly instead of failing silently.
Future<void> startGoogleSignIn(BuildContext context) async {
  if (!SupabaseEnv.configured) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Masuk dengan Google belum tersedia di build ini.'),
      ),
    );
    return;
  }
  try {
    await Supabase.instance.client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'com.subbar.duodle://login-callback',
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuka Google. Coba lagi.')),
      );
    }
  }
}

/// DS-02 OAuth section: "atau" divider, "Lanjut dengan" caption and the outlined Google pill.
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
          onPressed: busy ? null : () => startGoogleSignIn(context),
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
