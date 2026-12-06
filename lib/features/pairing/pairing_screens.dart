import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/data/mock_backend.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';

/// DS-03 Pairing / F02 (P0): two actions — create code / enter code.
/// Copy-share, expiry, waiting state, inviter identity + confirm.
/// Distinct messages for expired / invalid / already paired; never claims
/// success before the server confirms.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  InviteInfo? _invite;
  bool _creating = false;
  String? _error;

  Future<void> _createInvite() async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final invite = await ref.read(backendProvider).createInvite(user);
      setState(() => _invite = invite);
    } catch (e) {
      setState(
        () => _error = e.toString().contains('ALREADY_PAIRED')
            ? 'Kamu sudah terhubung dengan pasangan.'
            : 'Gagal membuat kode. Coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ajak pasanganmu', style: AppTypography.h1(context)),
              const SizedBox(height: AppSpacing.s),
              Text(
                'Satu orang membuat kode, satu orang memasukkannya. '
                'Kode hanya berlaku 15 menit dan bisa dipakai sekali.',
                style: AppTypography.bodyText(context)
                    .copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: AppSpacing.xl),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Buat kode')),
                  ButtonSegment(value: true, label: Text('Masukkan kode')),
                ],
                selected: const {false},
                onSelectionChanged: (v) {
                  if (v.first) context.push('/pairing/enter');
                },
              ),
              const SizedBox(height: 20),
              PaperCard(
                variant: PaperCardVariant.plain,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _invite == null
                          ? 'Undangan untuk pasangan'
                          : 'Kode undangan',
                      style: AppTypography.caption(context),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    if (_invite != null) ...[
                      Text(
                        _invite!.code,
                        style: AppTypography.display1(context)
                            .copyWith(letterSpacing: 4),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      Text(
                        'Berlaku sampai ${_formatTime(_invite!.expiresAt)}',
                        style: AppTypography.caption(context),
                      ),
                      const SizedBox(height: AppSpacing.m),
                      Row(
                        children: [
                          Expanded(
                            child: DoodleButton(
                              label: 'Salin kode',
                              variant: DoodleButtonVariant.secondary,
                              icon: Icons.copy_outlined,
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: _invite!.code),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Kode disalin.'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.m),
                          Expanded(
                            child: DoodleButton(
                              label: 'Batalkan',
                              variant: DoodleButtonVariant.text,
                              onPressed: () {
                                ref
                                    .read(backendProvider)
                                    .cancelInvite(_invite!.code, user!.id);
                                setState(() => _invite = null);
                              },
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Text(
                        'Kode berlaku 15 menit dan hanya bisa dipakai sekali.',
                        style: AppTypography.bodyText(context)
                            .copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.m),
                      DoodleButton(
                        label: 'Buat kode',
                        loading: _creating,
                        onPressed: _creating ? null : _createInvite,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.m),
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (_invite != null)
                PaperCard(
                  variant: PaperCardVariant.note,
                  child: Row(
                    children: [
                      const Icon(Icons.sync, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Menunggu pasangan…\nBagikan kode untuk memulai ruang kalian.',
                          style: AppTypography.caption(context),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'Punya kode dari pasangan?',
                style: AppTypography.title(context),
              ),
              const SizedBox(height: AppSpacing.m),
              DoodleButton(
                label: 'Masukkan kode',
                expanded: true,
                icon: Icons.edit_outlined,
                onPressed: () => context.push('/pairing/enter'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class EnterCodeScreen extends ConsumerStatefulWidget {
  const EnterCodeScreen({super.key});

  @override
  ConsumerState<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends ConsumerState<EnterCodeScreen> {
  final _codeController = TextEditingController();
  InvitePreview? _preview;
  bool _checking = false;
  bool _accepting = false;
  String? _error;

  Future<void> _checkCode() async {
    setState(() {
      _checking = true;
      _preview = null;
      _error = null;
    });
    try {
      final preview = await ref
          .read(backendProvider)
          .previewInvite(_codeController.text);
      setState(() => _preview = preview);
    } on PairingException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Gagal memeriksa kode. Coba lagi.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _accept() async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() {
      _accepting = true;
      _error = null;
    });
    try {
      await ref
          .read(backendProvider)
          .acceptInvite(acceptor: user, code: _codeController.text);
      await ref.read(sessionProvider.notifier).refreshCouple();
      if (mounted) context.go('/home');
    } on PairingException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Gagal melakukan pairing. Coba lagi.');
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Masukkan kode')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Kode undangan',
                  hintText: 'Contoh: KRT7MPQ2',
                ),
                style: AppTypography.title(context).copyWith(letterSpacing: 2),
                onChanged: (v) {
                  if (v.trim().length >= 8) _checkCode();
                },
              ),
              const SizedBox(height: AppSpacing.l),
              if (_checking) const LinearProgressIndicator(minHeight: 2),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: AppSpacing.l),
              ],
              if (_preview != null) ...[
                PaperCard(
                  variant: PaperCardVariant.note,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Undangan dari',
                        style: AppTypography.caption(context),
                      ),
                      Text(
                        _preview!.inviterName,
                        style: AppTypography.h2(context),
                      ),
                      const SizedBox(height: AppSpacing.s),
                      Text(
                        'Jika kamu menerima, ruang bersama akan dibuat untuk '
                        'kedua akun.',
                        style: AppTypography.bodyText(context)
                            .copyWith(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.l),
                DoodleButton(
                  label: 'Terima pairing',
                  expanded: true,
                  loading: _accepting,
                  onPressed: _accepting ? null : _accept,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
