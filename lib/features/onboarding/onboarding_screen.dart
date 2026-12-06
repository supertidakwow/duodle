import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../app/notebook.dart';
import '../../app/paper_widgets.dart';
import '../../app/journal_privacy.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Column(
                children: [
                  SizedBox(height: box.maxHeight * 0.09),
                  const Notebook(),
                  const SizedBox(height: 24),
                  Text(
                    'Satu ruang kecil,\ndua orang di dalamnya.',
                    textAlign: TextAlign.center,
                    style: script.copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Surat, mood, dan coretan kalian — hanya untuk berdua. Tanpa algoritma, tanpa skor hubungan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(height: 1.7, color: muted, fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.circle, size: 7, color: clay),
                      SizedBox(width: 6),
                      Icon(Icons.circle, size: 7, color: line),
                    ],
                  ),
                  SizedBox(height: box.maxHeight * 0.10),
                  FilledButton(
                    onPressed: () => context.push('/register'),
                    child: const Text('Mulai'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/login'),
                    child: const Text('Sudah punya akun? Masuk'),
                  ),
                  TextButton(
                    onPressed: () => open(context, const Privacy()),
                    child: const Text('Privasi & data kalian'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/contoh'),
                    child: const Text('Jelajahi jurnal contoh'),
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
