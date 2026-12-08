import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/mock_backend.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import 'auth_widgets.dart';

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
///
/// "Buat akun": name, email, password (min 8, visibility toggle). Success
/// goes back through the bootstrap guard (NAV-01) — the guard decides
/// whether the new account lands in pairing or in the room. No OAuth block:
/// Google/Apple are not implemented in v0.3 (FR-28), so nothing dead is
