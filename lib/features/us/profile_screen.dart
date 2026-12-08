import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/mock_backend.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/settings_card_tile.dart';
import '../../shared/widgets/stationery.dart';

/// SC-35 / DS-17 "Profil": own identity only — avatar medallion, editable
/// display name, read-only username/email, change-password flow and logout.
///
/// v0.3 audit (PRD-Design §6.1 "DS-17 Profil"): the duplicate app-lock
/// toggle is gone (Settings owns it, NAV-10), there is no navbar (this route
/// lives outside the shell), and the gear opens SC-17. Logout calls
/// `context.go('/')` and lets the bootstrap guard land on login/onboarding
/// (NAV-01) — the destination is never hardcoded here.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  late String _savedName;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _savedName = ref.read(sessionProvider).user?.displayName ?? '';
    _nameController = TextEditingController(text: _savedName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _dirty => _nameController.text.trim() != _savedName;

  void _resetName() {
    _nameController.text = _savedName;
    setState(() {});
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _saving || !_dirty) return;
    setState(() => _saving = true);
    ref.read(sessionProvider.notifier).updateDisplayName(name);
    _savedName = name;
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Nama tersimpan.')));
  }

  /// DS-17: leaving with an unsaved name asks before discarding.
  Future<bool> _confirmDiscardName() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buang perubahan nama?'),
        content: const Text(
          'Nama tampilan yang baru belum disimpan. Keluar sekarang akan '
          'mengembalikannya ke nama sebelumnya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Lanjut mengedit'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Buang',
              style: TextStyle(color: DuodleTheme.error),
            ),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  /// Shared exit: confirm the unsaved name first, then drop the edit so the
  /// pop itself is no longer dirty (avoids a second guard firing).
  Future<bool> _guardExit() async {
    if (!_dirty) return true;
    final discard = await _confirmDiscardName();
    if (!discard || !mounted) return false;
    _resetName();
    return true;
  }

  Future<void> _back() async {
    if (!await _guardExit()) return;
    if (!mounted) return;
    popOrGo(context, '/us');
  }

  Future<void> _changePassword() async {
    final email = ref.read(sessionProvider).user?.email;
    if (email == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ChangePasswordSheet(email: email),
    );
  }

  Future<void> _logout() async {
    await ref.read(sessionProvider.notifier).logout();
    if (!mounted) return;
    // NAV-01: the guard lands on login/onboarding — never hardcode it.
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    // FR-28: the handle is the account's username; fall back to the display
    // name only for legacy mock accounts created without one.
    final handle =
        user?.username ?? (user?.displayName.toLowerCase() ?? 'kamu');

    return PopScope<Object?>(
      canPop: !_dirty,
      // Android back / predictive pop: confirm, then drop the edit and pop.
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (!await _confirmDiscardName()) return;
        if (!context.mounted) return;
        _resetName();
        Navigator.of(context).pop(result);
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: _back,
            icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
          ),
          title: const Text('Profil'),
          actions: [
            IconButton(
              tooltip: 'Pengaturan & privasi',
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined,
                  color: DuodleTheme.ink),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              DuodleTheme.pageMargin,
              DuodleTheme.s,
              DuodleTheme.pageMargin,
              DuodleTheme.xxxl,
            ),
            children: [
              // Avatar medallion (DS-17).
              PaperCard(
                child: Center(
                  child: ProfileMedallion(
                    name: user?.displayName ?? 'Kamu',
                  ),
                ),
              ),

              const StationeryLabel('Akun'),

              // Editable display name; save appears only while dirty and the
              // dirty guard above protects every exit path.
              PaperCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: DuodleTheme.m,
                  vertical: DuodleTheme.xs,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.edit_outlined,
                        size: 18, color: DuodleTheme.primary),
                    const SizedBox(width: DuodleTheme.m),
                    Expanded(
                      child: TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _saveName(),
                        decoration: const InputDecoration(
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          labelText: 'Nama tampilan',
                        ),
                      ),
                    ),
                    const SizedBox(width: DuodleTheme.xs),
                    if (_dirty)
                      SizedBox(
                        width: DuodleTheme.minTouchTarget,
                        height: DuodleTheme.minTouchTarget,
                        child: IconButton(
                          tooltip: 'Simpan nama',
                          onPressed: _saving ? null : _saveName,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: DuodleTheme.primary,
                                  ),
                                )
                              : const Icon(
                                  Icons.check_rounded,
                                  color: DuodleTheme.primary,
                                ),
                        ),
                      ),
                  ],
                ),
              ),

              // FR-28: username and email are read-only identity.
              SettingsCardTile(
                icon: Icons.alternate_email,
                title: 'Nama pengguna',
                subtitle: '@$handle',
                trailing: const SizedBox.shrink(),
              ),
              SettingsCardTile(
                icon: Icons.mail_outline,
                title: 'Email',
                subtitle: user?.email ?? '—',
                trailing: const SizedBox.shrink(),
              ),

              const StationeryLabel('Keamanan'),
              SettingsCardTile(
                icon: Icons.key_outlined,
                title: 'Ubah kata sandi',
                subtitle: 'Perlu kata sandi saat ini',
                trailing: const TileChevron(),
                onTap: _changePassword,
              ),
              const SizedBox(height: DuodleTheme.s),
              Text(
                'Duodle 1.0 · dibuat untuk dua orang',
                textAlign: TextAlign.center,
                style: DuodleTheme.caption,
              ),
              const SizedBox(height: DuodleTheme.xxl),
              OutlinedButton(
                onPressed: _logout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: DuodleTheme.error,
                  side: const BorderSide(color: DuodleTheme.error, width: 1.5),
                  minimumSize:
                      const Size(double.infinity, DuodleTheme.minTouchTarget),
                ),
                child: const Text('Keluar dari akun'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// SC-35 reauth password change: current + new + confirm. Errors stay
/// generic (FR-01 discipline) — the mock never leaks more than "wrong".
class _ChangePasswordSheet extends ConsumerStatefulWidget {
  const _ChangePasswordSheet({required this.email});
  final String email;

  @override
  ConsumerState<_ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    String? problem;
    try {
      if (_next.text != _confirm.text) {
        problem = 'Konfirmasi kata sandi tidak cocok.';
      } else {
        await ref
            .read(backendProvider)
            .changePassword(
              email: widget.email,
              current: _current.text,
              next: _next.text,
            );
      }
    } on AuthException {
      problem = 'Kata sandi saat ini salah.';
    } on ValidationException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'Kata sandi belum bisa diubah. Coba lagi.';
    }
    if (!mounted) return;
    if (problem == null) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi diperbarui.')),
      );
      return;
    }
    setState(() {
      _error = problem;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keep the fields above the keyboard.
      padding: EdgeInsets.only(
        left: DuodleTheme.pageMargin,
        right: DuodleTheme.pageMargin,
        bottom: MediaQuery.viewInsetsOf(context).bottom + DuodleTheme.l,
        top: DuodleTheme.s,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ubah kata sandi', style: DuodleTheme.h2),
            const SizedBox(height: DuodleTheme.xs),
            Text('Kata sandi baru minimal 8 karakter.',
                style: DuodleTheme.caption),
            const SizedBox(height: DuodleTheme.l),
            TextField(
              controller: _current,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Kata sandi saat ini'),
            ),
            const SizedBox(height: DuodleTheme.m),
            TextField(
              controller: _next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi baru'),
            ),
            const SizedBox(height: DuodleTheme.m),
            TextField(
              controller: _confirm,
              obscureText: true,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                  labelText: 'Ulangi kata sandi baru'),
            ),
            if (_error != null) ...[
              const SizedBox(height: DuodleTheme.m),
              Row(
                children: [
                  const Icon(Icons.priority_high_rounded,
                      size: 16, color: DuodleTheme.error),
                  const SizedBox(width: DuodleTheme.xs),
                  Expanded(
                    child: Text(
                      _error!,
                      style: DuodleTheme.body.copyWith(
                          color: DuodleTheme.error),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: DuodleTheme.l),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _busy ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                          0, DuodleTheme.minTouchTarget),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: DuodleTheme.m),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: DuodleTheme.primary,
                      foregroundColor: DuodleTheme.onPrimary,
                      minimumSize: const Size(
                          0, DuodleTheme.minTouchTarget),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: DuodleTheme.onPrimary,
                            ),
                          )
                        : const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
