import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../shared/widgets/doodle_button.dart';

/// DS-01 Onboarding / F01 (P0): 1-2 illustrated pages, headline, CTA start,
/// login access, privacy link. No mandatory animation; no long tutorial.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
          child: Column(
            children: [
              const Spacer(flex: 2),
              // Small decorative doodle: an envelope. Decorative assets
              // carry semantics exclude (section 4.4).
              Icon(
                Icons.mail_outline_rounded,
                size: 88,
                color: AppColors.peach,
                semanticLabel: null,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'A little world,',
                style: AppTypography.display1(context),
                textAlign: TextAlign.center,
              ),
              Text(
                'drawn by two.',
                style: AppTypography.display1(context)
                    .copyWith(color: AppColors.primary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.l),
              Text(
                'Ruang privat untuk dua orang — surat kecil, mood, dan '
                'kenangan tanpa feed publik.',
                style: AppTypography.bodyText(context)
                    .copyWith(color: AppColors.inkMuted),
                textAlign: TextAlign.center,
              ),
              const Spacer(flex: 3),
              DoodleButton(
                label: 'Mulai',
                expanded: true,
                onPressed: () => context.push('/register'),
              ),
              const SizedBox(height: AppSpacing.m),
              DoodleButton(
                label: 'Sudah punya akun? Masuk',
                variant: DoodleButtonVariant.text,
                onPressed: () => context.push('/login'),
              ),
              const SizedBox(height: AppSpacing.m),
              // Privacy link required by DS-01.
              TextButton(
                onPressed: () => _showPrivacy(context),
                child: const Text('Cara kami menjaga privasimu'),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  void _showPrivacy(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.s, AppSpacing.xl, AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Privasi', style: AppTypography.h2(context)),
            const SizedBox(height: AppSpacing.m),
            Text(
              'Duodle tidak punya pencarian akun publik, feed publik, atau '
              'berbagi data tanpa persetujuan. Ruangmu hanya bisa diakses '
              'dua akun yang terhubung. Kamu bisa mengakhiri pairing kapan '
              'saja dan meminta penghapusan data.',
              style: AppTypography.bodyText(context),
            ),
          ],
        ),
      ),
    );
  }
}
