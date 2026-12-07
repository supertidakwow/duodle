import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/pairing_code_banner.dart';

/// App shell: page content plus the floating pill bottom nav from duodle.pen
/// (surface pill, shadow, inkMuted icons, primary active, terracotta FAB on
/// the center "Coretan" tab). Labels always visible.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  static const _paths = ['/home', '/memories', '/doodle', '/letters', '/us'];
  static const _labels = ['Beranda', 'Kenangan', 'Coretan', 'Surat', 'Kita'];
  static const _icons = [
    Icons.home_outlined,
    Icons.photo_library_outlined,
    Icons.edit_outlined,
    Icons.mail_outline,
    Icons.people_outline,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var index = _paths.indexWhere((p) => location.startsWith(p));
    if (index < 0) index = 0;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: Column(
        children: [
          // Pairing strip stays visible on all room tabs except Home,
          // matching the DS mockups.
          if (!location.startsWith('/home'))
            const PairingCodeBanner(
              code: '4F 2K 9Q',
              minutesLeft: 12,
              label: 'Kode pairing',
              unit: 'mnt',
            ),
          Expanded(child: child),
        ],
      ),
      extendBody: true,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DuodleTheme.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: DuodleTheme.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A382D28),
                offset: Offset(0, 3),
                blurRadius: 10,
              ),
            ],
          ),
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                for (var i = 0; i < _paths.length; i++)
                  Expanded(
                    child: _NavTab(
                      label: _labels[i],
                      icon: _icons[i],
                      active: index == i,
                      isFab: i == 2,
                      onTap: () => context.go(_paths[i]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.label,
    required this.icon,
    required this.active,
    required this.isFab,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool isFab;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? DuodleTheme.primary : DuodleTheme.muted;
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        onTap: onTap,
        customBorder: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isFab)
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: DuodleTheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: DuodleTheme.surface),
              )
            else
              Icon(icon, size: 23, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontFamily: DuodleTheme.fontBody,
                fontSize: 12,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: isFab ? DuodleTheme.muted : color,
              ),
            ),
          ],
        )),
      ),
    );
  }
}

/// Offline banner: cached-data notice, never penalizes.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(sessionProvider.select((s) => s.offline));
    if (!offline) return const SizedBox.shrink();
    return Material(
      color: DuodleTheme.vanilla,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DuodleTheme.pageMargin,
            vertical: DuodleTheme.s,
          ),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_outlined,
                  size: 16, color: DuodleTheme.warning),
              const SizedBox(width: DuodleTheme.s),
              Expanded(
                child: Text(
                  'Kamu sedang offline. Menampilkan data terakhir yang tersedia.',
                  style: DuodleTheme.listSubtitle.copyWith(
                    color: DuodleTheme.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
