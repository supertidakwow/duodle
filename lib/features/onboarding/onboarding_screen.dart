import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/widgets/doodle_button.dart';

/// SC-01 Onboarding (DS-01): one honest slide — no fake carousel indicator,
/// no dead demo entries. Mulai → daftar, Masuk → login, Privasi → dokumen.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: DuodleTheme.xl,
              vertical: DuodleTheme.xl,
            ),
            child: ConstrainedBox(
              // IntrinsicHeight gives the Column a bounded height so the
              // Spacers can flex within the viewport when content is short,
              // while the scroll view still grows when text scales up.
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(flex: 2),
                    // Handwritten hero line (Display token, Gochi Hand).
                    Text(
                      'Satu ruang kecil,\ndua orang di dalamnya.',
                      textAlign: TextAlign.center,
                      style: DuodleTheme.display1.copyWith(
                        fontSize: 30,
                        height: 40 / 30,
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.xl),
                    Text(
                      'Surat, mood, dan coretan kalian — hanya untuk berdua. '
                      'Tanpa algoritma, tanpa skor hubungan.',
                      textAlign: TextAlign.center,
                      style: DuodleTheme.body.copyWith(
                        color: DuodleTheme.inkMuted,
                        height: 26 / 16,
                      ),
                    ),
                    const Spacer(flex: 3),
                    DoodleButton(
                      label: 'Mulai',
                      expanded: true,
                      onPressed: () => context.go('/auth/register'),
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    DoodleButton(
                      label: 'Sudah punya akun? Masuk',
                      variant: DoodleButtonVariant.secondary,
                      expanded: true,
                      onPressed: () => context.go('/auth/login'),
                    ),
                    const SizedBox(height: DuodleTheme.l),
                    TextButton(
                      onPressed: () => context.push('/privacy-policy'),
                      child: const Text('Privasi & data kalian'),
                    ),
                    const SizedBox(height: DuodleTheme.s),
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
        ),
      ),
    );
  }
}
