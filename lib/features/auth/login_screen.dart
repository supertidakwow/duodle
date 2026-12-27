import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/errors.dart';
import '../../core/diagnostics/error_reporter.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/notice_strip.dart';
import 'auth_widgets.dart';
import 'register_screen.dart' show verifyEmailRoute;

/// DS-02 Login / SC-02 (P0, guard G).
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
      if (e.code == 'EMAIL_NOT_CONFIRMED') {
        if (mounted) {
          NoticeStrip.show(
            context,
            'Email belum diverifikasi. Cek kotak masuk atau kirim ulang.',
          );
          context.push(verifyEmailRoute(_emailController.text));
        }
        return;
      }
      ErrorReporter.trackEvent('auth_login_rejected', {'code': e.code});
      // FR-01: one generic message for a wrong password and an unknown
      if (mounted) {
        setState(
          () => _error = e.code == 'INVALID_CREDENTIALS'
              ? 'Email atau kata sandi salah. Coba lagi.'
              : 'Belum bisa masuk. Coba lagi sebentar ya.',
        );
      }
    } catch (e, st) {
      ErrorReporter.recordError('auth.login', e, st);
      // NAV-01: a network/auth failure is not a logout — keep the session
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
                  validator: validateEmail,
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
                  AuthInlineError(message: _error!),
                ],
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Masuk',
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: DuodleTheme.xl),
                AuthOAuthSection(busy: _busy),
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
/// goes back through the bootstrap guard (NAV-01) — the guard decides
