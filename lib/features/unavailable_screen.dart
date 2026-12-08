import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/theme/app_theme.dart';
import '../core/session/session_controller.dart';
import '../shared/nav.dart';
import '../shared/widgets/empty_state.dart';

/// SC-34 (P0): generic "content not available" surface for 403/404, a
/// removed object, or a route whose feature is flagged off. The message is
/// deliberately generic — it never confirms whether an object exists.
class UnavailableScreen extends ConsumerWidget {
  const UnavailableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    // Guard-aware parent (registry: "Parent sah atau SC-10/06/02").
    final fallback = session.phase != SessionPhase.authenticated
        ? '/onboarding'
        : session.isPaired
        ? '/home'
        : '/pairing';

    return PopScope<Object?>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(fallback);
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(backgroundColor: DuodleTheme.background),
        body: EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Konten tidak tersedia',
          message: 'Konten ini mungkin sudah dihapus, atau kamu tidak punya '
              'akses ke ruang tempat ia disimpan.',
          ctaLabel: 'Kembali',
          onCta: () => popOrGo(context, fallback),
        ),
      ),
    );
  }
}
