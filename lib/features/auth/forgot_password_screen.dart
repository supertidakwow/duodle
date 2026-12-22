import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import 'auth_widgets.dart';

/// SC-04 Lupa kata sandi (P0, guard G).
/// Email reset link with a generic confirmation that never reveals whether the address is registered.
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
            validator: validateEmail,
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: DuodleTheme.m),
            AuthInlineError(message: _error!),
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
        AuthNoticeCard(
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
