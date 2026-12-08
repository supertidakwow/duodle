import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../letters/letters_provider.dart';

/// NAV-02: four persistent tab branches (Beranda · Kenangan · Surat · Kita)
/// plus the center "Coretan" ACTION. Coretan is not a fifth branch — it
/// pushes the canvas over whichever branch is current, carrying that branch
/// as the typed return target (NAV-03).
///
/// Bottom bar per PRD-Design §5: capsule `#FFFCF6` with decorative outline,
/// 24 dp icons, Gaegu labels 14–16, selected `#A34E37`, inactive `#6F5B50`,
/// center terracotta disc with a white pencil, horizontal margin 16–20,
/// height 72–80 + safe area, pill radius 36–40, hit targets ≥ 48 dp,
/// no heavy shadow and no gradient. Labels reflow at large text scale —
/// they are never compressed with a FittedBox.
class HomeShell extends ConsumerWidget {
  const HomeShell({
    super.key,
    required this.shell,
    required this.location,
  });

  final StatefulNavigationShell shell;
  final String location;

  static const _tabs = <(String, IconData)>[
    ('Beranda', Icons.home_outlined),
    ('Kenangan', Icons.photo_library_outlined),
    ('Surat', Icons.mail_outline),
    ('Kita', Icons.people_outline),
  ];

  /// Branch index for the current location.
  int get _branch {
    if (location.startsWith('/memories')) return 1;
    if (location.startsWith('/letters')) return 2;
    if (location.startsWith('/us')) return 3;
    return 0;
  }

  void _selectTab(BuildContext context, int index) {
    // "Tab root memelihara scroll/selection; memilih tab tidak menumpuk
    // route." Re-tapping the active tab resets that branch to its root.
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  void _openCoretan(BuildContext context) {
    // RootNavigator push over the shell, with the current branch recorded so
    // the canvas returns there (NAV-02/NAV-03).
    context.push('/doodle?return=${Uri.encodeComponent(location)}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(lettersProvider).where((l) => !l.read).length;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      extendBody: true,
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: DuodleTheme.surface,
            borderRadius: BorderRadius.circular(38),
            border: Border.all(color: DuodleTheme.outlineDecorative),
          ),
          child: SizedBox(
            height: 76,
            child: Row(
              children: [
                _Tab(
                  label: _tabs[0].$1,
                  icon: _tabs[0].$2,
                  active: _branch == 0,
                  onTap: () => _selectTab(context, 0),
                ),
                _Tab(
                  label: _tabs[1].$1,
                  icon: _tabs[1].$2,
                  active: _branch == 1,
                  onTap: () => _selectTab(context, 1),
                ),
                // Center action: always primary, never a "selected" tab.
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Coretan',
                    child: InkWell(
                      onTap: () => _openCoretan(context),
                      customBorder: const CircleBorder(),
                      child: Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            color: DuodleTheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit_outlined,
                            size: 24,
                            color: DuodleTheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _Tab(
                  label: _tabs[2].$1,
                  icon: _tabs[2].$2,
                  active: _branch == 2,
                  onTap: () => _selectTab(context, 2),
                  badge: unread > 0,
                ),
                _Tab(
                  label: _tabs[3].$1,
                  icon: _tabs[3].$2,
                  active: _branch == 3,
                  onTap: () => _selectTab(context, 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.badge = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? DuodleTheme.primary : DuodleTheme.inkMuted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: badge ? '$label, ada pesan baru' : label,
        child: InkWell(
          onTap: onTap,
          customBorder: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
          child: SizedBox(
            height: 76,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icon, size: 24, color: color),
                    if (badge)
                      const Positioned(
                        right: -5,
                        top: -2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: DuodleTheme.primary,
                            shape: BoxShape.circle,
                            border: Border.fromBorderSide(
                              BorderSide(color: DuodleTheme.surface, width: 1.5),
                            ),
                          ),
                          child: SizedBox(width: 8, height: 8),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontFamily: DuodleTheme.fontBody,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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
              const Icon(
                Icons.wifi_off_outlined,
                size: 16,
                color: DuodleTheme.warning,
              ),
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
