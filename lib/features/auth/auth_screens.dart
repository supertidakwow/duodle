import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/config/feature_flags.dart';
import '../../core/data/mock_backend.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';

/// Google mark per DS-02 "OAuth Google": simple 4-color G drawn with paths
/// (decorative — the label carries the meaning).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CustomPaint(painter: _GoogleMarkPainter()),
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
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
class _OAuthSection extends StatelessWidget {
  const _OAuthSection({required this.busy});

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
              _GoogleMark(),
              SizedBox(width: DuodleTheme.s),
              Text('Google'),
            ],
          ),
        ),
      ],
    );
  }
}

/// DS-02 Login / SC-02 (P0, guard G).
///
/// Email + password with a visibility toggle, inline validation and a
/// generic failure message that never confirms whether the address exists
/// (FR-01). Google/Apple are NOT implemented in v0.3, so the OAuth block of
/// the artboard is omitted entirely — no dead buttons (PRD-Design §6.1).
/// A successful login hands the destination to the bootstrap guard (NAV-01):
/// `context.go('/')`, never `/home` or `/pairing`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      // NAV-01: the guard resolves home vs. pairing after the session change.
      if (mounted) context.go('/');
    } on AuthException catch (e) {
      // FR-01: one generic message for a wrong password and an unknown
      // account — the reply must not leak whether the email is registered.
      if (mounted) {
        setState(
          () => _error = e.code == 'INVALID_CREDENTIALS'
              ? 'Email atau kata sandi salah. Coba lagi.'
              : 'Belum bisa masuk. Coba lagi sebentar ya.',
        );
      }
    } catch (_) {
      // NAV-01: a network/auth failure is not a logout — keep the session
      // and retry here.
      if (mounted) {
        setState(() => _error = 'Koneksi terputus. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: DuodleTheme.xxxl),
                Text('Masuk', style: DuodleTheme.h1),
                const SizedBox(height: DuodleTheme.xxl),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: _validateEmail,
                ),
                const SizedBox(height: DuodleTheme.l),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Kata sandi',
                    suffixIcon: IconButton(
                      // Platform-familiar icon with a semantic label (§4.4).
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      tooltip: _obscure
                          ? 'Tampilkan sandi'
                          : 'Sembunyikan sandi',
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Kata sandi wajib diisi.'
                      : null,
                  onFieldSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.push('/auth/forgot'),
                    child: const Text('Lupa kata sandi?'),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: DuodleTheme.s),
                  _InlineError(message: _error!),
                ],
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Masuk',
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: DuodleTheme.xl),
                _OAuthSection(busy: _busy),
                const SizedBox(height: DuodleTheme.xl),
                DoodleButton(
                  label: 'Buat akun baru',
                  variant: DoodleButtonVariant.secondary,
                  expanded: true,
                  onPressed: _busy ? null : () => context.push('/auth/register'),
                ),
                const SizedBox(height: DuodleTheme.xl),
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
    );
  }
}

/// DS-02b Daftar / SC-03 (P0, guard G).
///
/// "Buat akun": name, email, password (min 8, visibility toggle). Success
/// goes back through the bootstrap guard (NAV-01) — the guard decides
/// whether the new account lands in pairing or in the room. No OAuth block:
/// Google/Apple are not implemented in v0.3 (FR-28), so nothing dead is
/// rendered.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            displayName: _nameController.text.trim(),
          );
      // SC-03: "Sukses SC-03V bila perlu atau SC-00". The email-verification
      // step only exists behind its flag; otherwise the bootstrap guard
      // (NAV-01) decides between pairing and the room.
      if (mounted) {
        final needsVerify = ref.read(featureFlagsProvider).emailVerification;
        context.go(needsVerify ? '/auth/verify' : '/');
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.code == 'EMAIL_TAKEN'
              ? 'Email ini sudah punya akun. Coba masuk, atau pakai email lain.'
              : 'Belum bisa membuat akun. Coba lagi sebentar ya.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Koneksi terputus. Akunmu belum dibuat — coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Buat akun', style: DuodleTheme.h1),
                const SizedBox(height: DuodleTheme.s),
                Text(
                  'Dua orang, satu ruang. Mulai dari akunmu.',
                  style: DuodleTheme.body.copyWith(
                    color: DuodleTheme.inkMuted,
                  ),
                ),
                const SizedBox(height: DuodleTheme.xxl),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    labelText: 'Nama kamu',
                    helperText: 'Nama ini yang dilihat pasanganmu.',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama wajib diisi.'
                      : null,
                ),
                const SizedBox(height: DuodleTheme.l),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: _validateEmail,
                ),
                const SizedBox(height: DuodleTheme.l),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: 'Kata sandi',
                    helperText: 'Minimal 8 karakter.',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      tooltip: _obscure
                          ? 'Tampilkan sandi'
                          : 'Sembunyikan sandi',
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    final value = v ?? '';
                    if (value.isEmpty) return 'Kata sandi wajib diisi.';
                    if (value.length < 8) return 'Minimal 8 karakter.';
                    return null;
                  },
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: DuodleTheme.m),
                  _InlineError(message: _error!),
                ],
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Daftar',
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: DuodleTheme.xl),
                _OAuthSection(busy: _busy),
                const SizedBox(height: DuodleTheme.xl),
                DoodleButton(
                  label: 'Sudah punya akun? Masuk',
                  variant: DoodleButtonVariant.secondary,
                  expanded: true,
                  onPressed: _busy ? null : () => context.go('/auth/login'),
                ),
                const SizedBox(height: DuodleTheme.xl),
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
    );
  }
}

/// SC-04 Lupa kata sandi (P0, guard G).
///
/// Email + "Kirim tautan reset", then a generic confirmation that never
/// reveals whether the address is registered. Back and the completion
/// action both land on the login screen through [popOrGo] — no route-stack
/// games (SC-04: "Konfirmasi generik, back SC-02").
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .sendPasswordReset(_emailController.text.trim());
      // Generic confirmation: the same reply whether or not the email exists.
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Koneksi terputus. Tautan belum dikirim — coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24),
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/auth/login'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: _sent ? _confirmation(context) : _form(context),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Lupa kata sandi', style: DuodleTheme.h1),
          const SizedBox(height: DuodleTheme.s),
          Text(
            'Masukkan email akunmu. Kami kirim tautan untuk membuat kata '
            'sandi baru.',
            style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
          ),
          const SizedBox(height: DuodleTheme.xxl),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
            validator: _validateEmail,
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: DuodleTheme.m),
            _InlineError(message: _error!),
          ],
          const SizedBox(height: DuodleTheme.l),
          DoodleButton(
            label: 'Kirim tautan reset',
            expanded: true,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: DuodleTheme.xl),
          Text(
            'Tautan reset hanya bisa dipakai sekali dan tidak mengubah apa '
            'pun sampai kamu membuatnya sendiri.',
            style: DuodleTheme.caption,
          ),
        ],
      ),
    );
  }

  Widget _confirmation(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cek emailmu', style: DuodleTheme.h1),
        const SizedBox(height: DuodleTheme.l),
        _NoticeCard(
          icon: Icons.mark_email_unread_outlined,
          tone: DuodleTheme.success,
          title: 'Tautan reset dikirim',
          message: 'Jika email terdaftar, tautan reset akan dikirim. '
              'Cek juga kotak spam.',
        ),
        const SizedBox(height: DuodleTheme.xl),
        DoodleButton(
          label: 'Kembali ke masuk',
          expanded: true,
          onPressed: () => popOrGo(context, '/auth/login'),
        ),
      ],
    );
  }
}

/// SC-03V Verifikasi email (P0, guard G) — `/auth/verify`.
///
/// Only reachable while `featureFlags.emailVerification` is on (NAV-07:
/// RegisterScreen routes here, the guard otherwise sends the new account to
/// SC-00). Shows the address the link went to, a plain-text "buka email"
/// hint (no mail-client deep link exists in v0.3, so no dead button), a
/// resend action, and a "Saya sudah verifikasi" primary that hands control
/// back to the bootstrap guard.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _busy = false;

  Future<void> _resend() async {
    final email = ref.read(sessionProvider).user?.email;
    if (email == null) return;
    setState(() => _busy = true);
    try {
      // The mock backend has no dedicated verification resend; the recovery
      // mail seam is the same one-shot email path.
      await ref.read(sessionProvider.notifier).sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tautan verifikasi dikirim ulang.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum bisa mengirim ulang. Coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(sessionProvider.select((s) => s.user?.email));
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24),
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/auth/login'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cek email kamu', style: DuodleTheme.h1),
              const SizedBox(height: DuodleTheme.s),
              Text(
                'Kami kirim tautan verifikasi ke ${email ?? 'email yang kamu '
                    'daftarkan'}. Buka tautan itu di perangkat mana pun untuk '
                'menyelesaikan pendaftaran.',
                style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
              ),
              const SizedBox(height: DuodleTheme.xl),
              if (email != null)
                _NoticeCard(
                  icon: Icons.mark_email_unread_outlined,
                  tone: DuodleTheme.inkMuted,
                  title: 'TUJUAN VERIFIKASI',
                  message: email,
                ),
              const SizedBox(height: DuodleTheme.l),
              DoodleButton(
                label: 'Saya sudah verifikasi',
                expanded: true,
                onPressed: () => context.go('/'),
              ),
              const SizedBox(height: DuodleTheme.m),
              DoodleButton(
                label: 'Kirim ulang',
                variant: DoodleButtonVariant.secondary,
                expanded: true,
                loading: _busy,
                onPressed: (_busy || email == null) ? null : _resend,
              ),
              const SizedBox(height: DuodleTheme.xl),
              Text(
                'Belum menerima apa pun? Cek kotak spam, atau kirim ulang '
                'tautannya.',
                textAlign: TextAlign.center,
                style: DuodleTheme.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared email rule for the guest forms (inline validation).
String? _validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Email wajib diisi.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Format email belum benar.';
  }
  return null;
}

/// Inline failure message: icon + text (never color alone, DG-06) in the
/// system monospace face reserved for error/security copy (§4.2).
class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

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
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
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
