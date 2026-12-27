import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, OtpType;
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/widgets/notice_strip.dart';
import '../../core/data/errors.dart';
import '../../core/diagnostics/error_reporter.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import 'auth_widgets.dart';

String verifyEmailRoute(String email) =>
    '/auth/verify?email=${Uri.encodeComponent(email.trim())}';

/// DS-02b Daftar / SC-03 (P0, guard G).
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
      // SC-03: direct signup with session goes through bootstrap; unconfirmed
      // signups throw EMAIL_NOT_CONFIRMED and route to VerifyEmailScreen.
      if (mounted) context.go('/');
    } on AuthException catch (e) {
      if (e.code == 'EMAIL_NOT_CONFIRMED') {
        if (mounted) {
          context.go(verifyEmailRoute(_emailController.text));
        }
        return;
      }
      ErrorReporter.trackEvent('auth_register_rejected', {'code': e.code});
      if (mounted) {
        setState(
          () => _error = e.code == 'EMAIL_TAKEN'
              ? 'Email ini sudah punya akun. Coba masuk, atau pakai email lain.'
              : 'Belum bisa membuat akun. Coba lagi sebentar ya.',
        );
      }
    } catch (e, st) {
      ErrorReporter.recordError('auth.register', e, st);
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
                  validator: validateEmail,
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
                  AuthInlineError(message: _error!),
                ],
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Daftar',
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: DuodleTheme.xl),
                AuthOAuthSection(busy: _busy),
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

/// SC-03V Verifikasi email (P0, guard G) — `/auth/verify`.
/// Only reachable while `featureFlags.emailVerification` is on (NAV-07:
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.email});

  final String? email;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _busy = false;

  Future<void> _resend() async {
    final email = widget.email ?? ref.read(sessionProvider).user?.email;
    if (email == null) return;
    setState(() => _busy = true);
    try {
      await Supabase.instance.client.auth.resend(type: OtpType.signup, email: email);
      if (mounted) {
        NoticeStrip.show(context, 'Tautan verifikasi dikirim ulang.');
      }
    } catch (e, st) {
      ErrorReporter.recordError('auth.resend_verify', e, st);
      if (mounted) {
        NoticeStrip.show(context, 'Belum bisa mengirim ulang. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email =
        widget.email ?? ref.watch(sessionProvider.select((s) => s.user?.email));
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
                AuthNoticeCard(
                  icon: Icons.mark_email_unread_outlined,
                  tone: DuodleTheme.inkMuted,
                  title: 'TUJUAN VERIFIKASI',
                  message: email,
                ),
              const SizedBox(height: DuodleTheme.l),
              DoodleButton(
                label: 'Saya sudah verifikasi',
                expanded: true,
                onPressed: () {
                  final signedIn = ref.read(sessionProvider).phase ==
                      SessionPhase.authenticated;
                  context.go(signedIn ? '/' : '/auth/login');
                },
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

