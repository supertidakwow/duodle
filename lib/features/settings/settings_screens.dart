import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../../core/media/room_keys.dart';
import 'room_keys_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/theme_mode_provider.dart';
import '../../shared/widgets/notice_strip.dart';
import '../../core/config/feature_flags.dart';
import '../../core/data/errors.dart';
import '../../core/data/models.dart';
import '../../core/location/live_location_controller.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_toggle.dart';
import '../../shared/widgets/settings_card_tile.dart';
import '../../shared/widgets/stationery.dart';

/// SC-17 / DS-08 "Pengaturan & privasi" — the single owner of preferences
/// SC-17 / DS-08 "Pengaturan & privasi" — the single owner of preferences (NAV-10).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final backend = ref.read(backendProvider);
    final flags = ref.watch(featureFlagsProvider);
    final prefs = user == null
        ? <NotificationCategory>{}
        : backend.preferencesOf(user.id);
    final notificationsOn = prefs.isNotEmpty;
    final partnerName = session.couple?.partnerName ?? 'Pasanganmu';

    void setCategory(NotificationCategory category, bool enabled) {
      if (user == null) return;
      backend.setPreference(user.id, category, enabled);
      setState(() {});
    }

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, session.isPaired ? '/us' : '/pairing'),
          icon: Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Pengaturan & privasi'),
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
            if (user != null && session.isPaired && session.couple?.partnerId != null)
              SettingsCardTile(
                icon: Icons.key_outlined,
                title: 'Kunci dan pemulihan',
                subtitle: 'Verifikasi pasangan dan cadangkan identitas',
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final couple = session.couple!;
                  final keys = RoomKeys(Supabase.instance.client,user.id,couple.id);
                  final restored = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => RoomKeysScreen(keys,couple.partnerId!)));
                  if (restored == true && mounted) {
                    await ref.read(sessionProvider.notifier).refreshCouple();
                    if (context.mounted) {
                      NoticeStrip.show(
                        context,
                        'Identitas dipulihkan. Verifikasi ulang kunci pasangan.',
                      );
                    }
                  }
                },
              ),
            const StationeryLabel('Tampilan'),
            const _ThemeModeCard(),
            const StationeryLabel('Notifikasi'),
            SettingsCardTile(
              icon: Icons.notifications_outlined,
              title: 'Notifikasi umum',
              subtitle: 'Surat, mood, kenangan & coretan',
              trailing: _touchToggle(
                value: notificationsOn,
                onChanged: user == null
                    ? null
                    : (v) {
                        // Master gate: turning it off mutes every category;
                        for (final c in NotificationCategory.values) {
                          backend.setPreference(user.id, c, v);
                        }
                        setState(() {});
                      },
              ),
            ),
            // SC-18: inline category switches — no push route, feedback here.
            if (notificationsOn && user != null)
              for (final category in NotificationCategory.values)
                SettingsCardTile(
                  icon: _categoryIcon(category),
                  title: _categoryLabel(category),
                  subtitle: _categorySubtitle(category),
                  trailing: _touchToggle(
                    value: prefs.contains(category),
                    onChanged: (v) => setCategory(category, v),
                  ),
                ),
            SettingsCardTile(
              icon: Icons.visibility_off_outlined,
              title: 'Pratinjau isi',
              subtitle: 'Sembunyikan kutipan surat',
              trailing: _touchToggle(
                value: backend.notificationPreview,
                onChanged: (v) =>
                    setState(() => backend.notificationPreview = v),
              ),
            ),
            SettingsCardTile(
              icon: Icons.vibration_outlined,
              title: 'Getar',
              subtitle: 'Hanya saat terhubung',
              trailing: _touchToggle(
                value: backend.vibration,
                onChanged: (v) => setState(() => backend.vibration = v),
              ),
            ),

            const StationeryLabel('Privasi'),
            if (ref.watch(liveLocationEnabledProvider) && session.isPaired)
              SettingsCardTile(
                icon: Icons.my_location_rounded,
                title: 'Lokasi langsung',
                subtitle: ref.watch(liveLocationProvider).isSharing
                    ? 'Aktif di latar belakang'
                    : 'Nonaktif',
                trailing: const TileChevron(),
                onTap: () => context.push('/us/location'),
              ),
            SettingsCardTile(
              icon: Icons.lock_outline,
              title: 'Kunci aplikasi',
              subtitle: 'Butuh verifikasi Android untuk membuka',
              trailing: _touchToggle(
                value: backend.appLockEnabled,
                onChanged: (v) => setState(() => backend.appLockEnabled = v),
              ),
            ),
            SettingsCardTile(
              icon: Icons.person_off_outlined,
              title: 'Sembunyikan status mood',
              subtitle: '$partnerName tidak melihat detail',
              trailing: _touchToggle(
                value: !backend.moodVisible,
                onChanged: (v) => setState(() => backend.moodVisible = !v),
              ),
            ),
            SettingsCardTile(
              icon: Icons.storage_outlined,
              title: 'Penyimpanan foto',
              subtitle: 'Ukuran cache & pembersihan',
              trailing: const TileChevron(),
              onTap: () => context.push('/settings/storage'),
            ),

            const StationeryLabel('Akun'),
            SettingsCardTile(
              icon: Icons.person_outline,
              title: 'Profil',
              subtitle: user == null
                  ? '—'
                  : 'Kamu · @${user.username ?? user.displayName.toLowerCase()}',
              trailing: const TileChevron(),
              onTap: () => context.push('/profile'),
            ),
            SettingsCardTile(
              icon: Icons.mail_outline,
              title: 'Email',
              subtitle: user?.email ?? '—',
              trailing: const SizedBox.shrink(),
            ),
            SettingsCardTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privasi & data',
              subtitle: 'Apa yang kami simpan',
              trailing: const TileChevron(),
              onTap: () => context.push('/privacy-policy'),
            ),
            // SC-42: hidden entirely while the export policy is not ready —
            if (flags.dataExport)
              SettingsCardTile(
                icon: Icons.download_outlined,
                title: 'Unduh data kalian',
                subtitle: 'Termasuk surat & foto',
                trailing: const TileChevron(),
                onTap: () => context.push('/settings/export'),
              ),

            const StationeryLabel('Zona berbahaya'),
            _DangerZone(),
            const SizedBox(height: DuodleTheme.s),
            Text(
              'Salinan yang sudah diunduh atau diambil layar di perangkat '
              'lain tidak dapat dijamin terhapus.',
              style: DuodleTheme.caption,
            ),
          ],
        ),
      ),
    );
  }

  static IconData _categoryIcon(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.letters => Icons.mail_outline,
        NotificationCategory.moods => Icons.mood_outlined,
        NotificationCategory.memories => Icons.photo_library_outlined,
        NotificationCategory.doodles => Icons.brush_outlined,
      };

  static String _categoryLabel(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.letters => 'Surat',
        NotificationCategory.moods => 'Mood',
        NotificationCategory.memories => 'Kenangan',
        NotificationCategory.doodles => 'Coretan',
      };

  static String _categorySubtitle(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.letters => 'Ada surat masuk',
        NotificationCategory.moods => 'Mood pasangan diperbarui',
        NotificationCategory.memories => 'Kenangan baru dibagikan',
        NotificationCategory.doodles => 'Coretan dikirim',
      };
}

/// 48 dp hit target around the 44×26 pill (contract: touch targets ≥ 48).
Widget _touchToggle({required bool value, ValueChanged<bool>? onChanged}) {
  return ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: DuodleTheme.minTouchTarget,
      minHeight: DuodleTheme.minTouchTarget,
    ),
    child: Center(
      child: IgnorePointer(
        ignoring: onChanged == null,
        child: Opacity(
          opacity: onChanged == null ? 0.4 : 1,
          child: PaperToggle(value: value, onChanged: onChanged ?? (_) {}),
        ),
      ),
    ),
  );
}

class _ThemeModeCard extends ConsumerWidget {
  const _ThemeModeCard();

  static const _options = <(ThemeMode, String, IconData)>[
    (ThemeMode.system, 'Sistem', Icons.brightness_auto_outlined),
    (ThemeMode.light, 'Terang', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Gelap', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(themeModeProvider);
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.xs),
      decoration: BoxDecoration(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
        border: Border.all(color: DuodleTheme.line),
      ),
      child: Row(
        children: [
          for (final (mode, label, icon) in _options)
            Expanded(
              child: Semantics(
                button: true,
                selected: active == mode,
                label: 'Tema $label',
                child: InkWell(
                  onTap: () =>
                      ref.read(themeModeProvider.notifier).setMode(mode),
                  borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: DuodleTheme.minTouchTarget,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: DuodleTheme.xs,
                      vertical: DuodleTheme.s,
                    ),
                    decoration: BoxDecoration(
                      color: active == mode
                          ? DuodleTheme.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        DuodleTheme.chipRadius,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: 16,
                            color: active == mode
                                ? DuodleTheme.onPrimary
                                : DuodleTheme.inkMuted,
                          ),
                          const SizedBox(width: DuodleTheme.xs),
                          Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: DuodleTheme.fontBody,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: active == mode
                                  ? DuodleTheme.onPrimary
                                  : DuodleTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// DS-08 danger zone: error-toned outlined card, two exits.
class _DangerZone extends ConsumerWidget {
  const _DangerZone();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paired = ref.watch(sessionProvider).isPaired;
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.l),
      decoration: BoxDecoration(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        border: Border.all(color: DuodleTheme.error, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Zona berbahaya',
            style: DuodleTheme.title.copyWith(color: DuodleTheme.error),
          ),
          const SizedBox(height: DuodleTheme.s),
          Text(
            paired
                ? 'Mengakhiri ruang bersama akan mencabut akses kedua akun ke '
                    'semua konten bersama. Tindakan ini tidak bisa dibatalkan.'
                : 'Menghapus akun akan menghapus seluruh datamu secara '
                    'permanen. Tindakan ini tidak bisa dibatalkan.',
            style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
          ),
          const SizedBox(height: DuodleTheme.l),
          if (paired)
            Row(
              children: [
                Expanded(
                  child: DoodleButton(
                    label: 'Akhiri ruang',
                    variant: DoodleButtonVariant.secondary,
                    onPressed: () => _confirmUnpair(context, ref),
                  ),
                ),
                const SizedBox(width: DuodleTheme.m),
                Expanded(
                  child: DoodleButton(
                    label: 'Hapus akun',
                    onPressed: () => _confirmDelete(context, ref),
                  ),
                ),
              ],
            )
          else
            DoodleButton(
              label: 'Hapus akun',
              expanded: true,
              onPressed: () => _confirmDelete(context, ref),
            ),
        ],
      ),
    );
  }

  /// SC-19: dialog mirrors `S · Unpair Confirm.webp` — "Batal" text button,
  /// /pairing (NAV-01), so we only `go('/')`.
  Future<void> _confirmUnpair(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Akhiri ruang bersama?'),
        content: const Text(
          'Mengakhiri ruang bersama akan mencabut akses kedua akun ke semua '
          'konten bersama. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: DuodleTheme.inverseSurface,
              foregroundColor: DuodleTheme.onInverseSurface,
            ),
            child: const Text('Ya, akhiri'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(sessionProvider.notifier).unpair();
    if (context.mounted) context.go('/');
  }

  /// SC-20: reauth (FR-06) before deletion.
  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final email = ref.read(sessionProvider).user?.email;
    if (email == null || !context.mounted) return;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (password == null || !context.mounted) return;

    // Reauth first; only then request the deletion.
    try {
      await ref.read(backendProvider).login(email: email, password: password);
    } on AuthException {
      if (context.mounted) {
        NoticeStrip.show(context, 'Kata sandi salah. Coba lagi.');
      }
      return;
    } catch (_) {
      if (context.mounted) {
        NoticeStrip.show(context, 'Belum bisa menghapus akun. Coba lagi.');
      }
      return;
    }
    if (!context.mounted) return;
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
    } on AuthException catch (e) {
      if (context.mounted) NoticeStrip.show(context, e.message);
      return;
    } on ConflictException catch (e) {
      if (context.mounted) NoticeStrip.show(context, e.message);
      return;
    } catch (_) {
      if (context.mounted) {
        NoticeStrip.show(context, 'Belum bisa menghapus akun. Coba lagi.');
      }
      return;
    }
    if (context.mounted) context.go('/');
  }
}

/// Reauth + consequences dialog for SC-20. Emits the entered password only
/// when the user confirms; the confirm button enables as the field fills.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Hapus akun?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Seluruh datamu dihapus dan akses ke ruang bersama dicabut '
            'permanen. Pasanganmu tetap bisa memakai aplikasinya sendiri.',
          ),
          const SizedBox(height: DuodleTheme.m),
          TextField(
            controller: _password,
            obscureText: true,
            keyboardType: TextInputType.visiblePassword,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Kata sandi'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        DoodleButton(
          label: 'Hapus akun',
          variant: DoodleButtonVariant.destructive,
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_password.text),
        ),
      ],
    );
  }
}

/// SC-41 "Penyimpanan foto": local cache size + clear.
class StorageScreen extends ConsumerStatefulWidget {
  const StorageScreen({super.key});

  @override
  ConsumerState<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends ConsumerState<StorageScreen> {
  int _cacheBytes = 0;
  bool _cleared = false;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  void _measure() {
    final session = ref.read(sessionProvider);
    final couple = session.couple;
    var bytes = session.coverImage?.length ?? 0;
    if (couple != null) {
      for (final memory in ref.read(backendProvider).memoriesOf(couple)) {
        for (final photo in memory.photos) {
          bytes += photo.length;
        }
      }
    }
    setState(() {
      _cacheBytes = bytes;
      _cleared = false;
    });
  }

  String get _sizeLabel {
    const mb = 1024 * 1024;
    if (_cacheBytes >= mb) {
      final value = _cacheBytes / mb;
      final text =
          value >= 10 ? value.round().toString() : value.toStringAsFixed(1);
      return '± $text MB';
    }
    if (_cacheBytes >= 1024) {
      return '± ${(_cacheBytes / 1024).round()} KB';
    }
    return _cleared ? '0 KB' : '± $_cacheBytes B';
  }

  Future<void> _clearCache() async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'Bersihkan cache?',
      message:
          'Foto yang tersimpan di perangkat ini dibersihkan. Isi ruang '
          'kalian tidak terhapus — foto dimuat ulang saat dibutuhkan.',
      confirmLabel: 'Bersihkan',
    );
    if (!ok || !mounted) return;
    setState(() {
      _cacheBytes = 0;
      _cleared = true;
    });
    NoticeStrip.show(context, 'Cache lokal dibersihkan.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/settings'),
          icon: Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Penyimpanan foto'),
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
            const StationeryLabel('Perangkat ini'),
            SettingsCardTile(
              icon: Icons.photo_library_outlined,
              title: 'Cache lokal (simulasi)',
              subtitle: 'Foto kenangan & foto latar yang tersimpan di sini',
              trailing: Text(
                _sizeLabel,
                style: DuodleTheme.listTitle.copyWith(
                    color: DuodleTheme.primary),
              ),
            ),
            const SizedBox(height: DuodleTheme.l),
            DoodleButton(
              label: 'Bersihkan cache',
              variant: DoodleButtonVariant.destructive,
              expanded: true,
              onPressed: _clearCache,
            ),
            const SizedBox(height: DuodleTheme.l),
            Text(
              'Angka ini hanya menghitung data yang aplikasi ini pegang di '
              'perangkat saat ini. Kuota penyimpanan server menyusul bersama '
              'backend nyata.',
              style: DuodleTheme.caption,
            ),
          ],
        ),
      ),
    );
  }
}
