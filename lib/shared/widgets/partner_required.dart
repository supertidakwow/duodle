import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import 'empty_state.dart';

/// Shown on screens that need BOTH people (letters composer, memory editor,
/// bucket list) while the account is still unpaired. The room can be
/// browsed before pairing, but these actions cannot.
class PartnerRequiredScreen extends StatelessWidget {
  const PartnerRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: EmptyState(
          icon: Icons.people_outline,
          title: 'Butuh pasangan dulu',
          message: 'Layar ini dipakai berdua. Ajak pasanganmu masuk ke ruang '
              'kalian untuk melanjutkan.',
          ctaLabel: 'Ajak pasangan',
          onCta: () => context.go('/pairing'),
        ),
      ),
    );
  }
}
