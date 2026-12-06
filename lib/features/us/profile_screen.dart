import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/stationery.dart';
import '../../shared/widgets/paper_card.dart';

/// DS-17 Profile: edit own display name; partner data is read-only.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: ref.read(sessionProvider).user?.displayName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    // In the mock this updates the local profile; server-side PATCH /me
    // in the real backend.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      ref.read(sessionProvider.notifier).updateDisplayName(name);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profil tersimpan.')));
      context.go('/us');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            PaperCard(
              child: ProfileMedallion(
                name: session.user?.displayName ?? 'Kamu',
              ),
            ),
            const StationeryLabel('Akun'),

            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama tampilan'),
            ),
            const SizedBox(height: AppSpacing.l),
            TextFormField(
              initialValue: session.user?.email,
              enabled: false,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: AppSpacing.l),
            TextFormField(
              initialValue: session.couple?.partnerName,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Nama pasangan',
                helperText:
                    'Hanya pasangan yang bisa mengubah namanya sendiri.',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            DoodleButton(
              label: 'Simpan perubahan',
              expanded: true,
              loading: _busy,
              onPressed: _busy ? null : _save,
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () async {
                await ref.read(sessionProvider.notifier).logout();
                if (context.mounted) context.go('/onboarding');
              },
              child: const Text('Keluar dari akun'),
            ),
            const SizedBox(height: 16),
            Text(
              'Duodle · dibuat untuk dua orang',
              textAlign: TextAlign.center,
              style: AppTypography.caption(context),
            ),
          ],
        ),
      ),
    );
  }
}
