import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../app/paper_widgets.dart';
import '../../app/postcard.dart';
import '../../app/journal_privacy.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PageBody([
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'duodle.',
              style: script.copyWith(fontSize: 38, fontWeight: FontWeight.bold),
            ),
            IconButton(
              tooltip: 'Privasi',
              icon: const Icon(Icons.lock_outline_rounded),
              onPressed: () => open(context, const Privacy()),
            ),
          ],
        ),
        const Divider(),
        const SizedBox(height: 24),
        Align(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).height < 650 ? 220 : 360,
            ),
            child: const Postcard(),
          ),
        ),
        gap,
        Text(
          'A little world,',
          style: script.copyWith(fontSize: 58, fontWeight: FontWeight.w600),
        ),
        Text(
          'drawn by two.',
          style: script.copyWith(
            fontSize: 58,
            color: clay,
            fontWeight: FontWeight.w600,
          ),
        ),
        gap,
        const Text(
          'Ruang kecil untuk menyimpan surat, suasana hati, dan kenangan kalian berdua.',
          style: TextStyle(fontSize: 17, height: 1.5),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.push('/register'),
          child: const Text('Mulai'),
        ),
        TextButton(
          onPressed: () => context.push('/login'),
          child: const Text('Sudah punya akun? Masuk'),
        ),
        const Divider(),
        Entry(
          Icons.auto_stories_outlined,
          'Jelajahi jurnal contoh',
          () => context.push('/contoh'),
        ),
      ], eager: true),
    ),
  );
}
