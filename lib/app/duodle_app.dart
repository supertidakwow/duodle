import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'theme/app_theme.dart';
import 'paper_widgets.dart';
import 'postcard.dart';
import 'journal.dart';

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const Welcome()),
    GoRoute(
      path: '/akun/:mode',
      builder: (_, s) => Account(mode: s.pathParameters['mode']!),
    ),
    GoRoute(path: '/pairing', builder: (_, _) => const Pairing()),
    GoRoute(path: '/privasi', builder: (_, _) => const Privacy()),
    GoRoute(path: '/contoh', builder: (_, _) => const Journal()),
  ],
);

class DuodleApp extends StatelessWidget {
  const DuodleApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Duodle',
    debugShowCheckedModeBanner: false,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: buildAppTheme(),
    routerConfig: _router,
  );
}

class Welcome extends StatelessWidget {
  const Welcome({super.key});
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
              onPressed: () => context.push('/privasi'),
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
          onPressed: () => context.push('/akun/daftar'),
          child: const Text('Mulai'),
        ),
        TextButton(
          onPressed: () => context.push('/akun/masuk'),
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

class Privacy extends StatelessWidget {
  const Privacy({super.key});
  @override
  Widget build(BuildContext context) => const PaperPage('Privasi ruangmu', [
    Icon(Icons.mark_email_read_outlined, size: 54, color: clay),
    Section('Jurnal contoh'),
    Text(
      'Perubahan di jurnal contoh hanya disimpan selama sesi ini. Menutup contoh akan menghapus isinya.',
    ),
    Section('Ruang bersama'),
    Text(
      'Masuk dan undangan memerlukan layanan akun. Versi ini belum terhubung. Surat, foto, dan coretan di contoh tidak dikirim ke pasangan.',
    ),
  ]);
}

class Account extends StatefulWidget {
  final String mode;
  const Account({super.key, required this.mode});
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  final key = GlobalKey<FormState>();
  bool obscure = true;
  bool attempted = false;
  @override
  Widget build(BuildContext context) {
    final reset = widget.mode == 'reset', signup = widget.mode == 'daftar';
    final title = reset
        ? 'Atur ulang sandi'
        : signup
        ? 'Buat akun'
        : 'Selamat datang';
    return PaperPage(title, [
      const Text(
        'Layanan akun belum terhubung. Kamu bisa menjelajahi jurnal contoh tanpa akun.',
      ),
      gap,
      Paper(
        Form(
          key: key,
          child: Column(
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                validator: (v) =>
                    RegExp(r'^\S+@\S+\.\S+$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Masukkan alamat email yang valid.',
              ),
              if (!reset) ...[
                gap,
                TextFormField(
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Kata sandi',
                    suffixIcon: IconButton(
                      tooltip: obscure
                          ? 'Tampilkan sandi'
                          : 'Sembunyikan sandi',
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => obscure = !obscure),
                    ),
                  ),
                  validator: (v) =>
                      (v ?? '').isEmpty ? 'Masukkan kata sandi.' : null,
                ),
              ],
              gap,
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    setState(() => attempted = true);
                  }
                },
                child: Text(
                  reset
                      ? 'Kirim tautan'
                      : signup
                      ? 'Daftar'
                      : 'Masuk',
                ),
              ),
              if (attempted)
                const Text(
                  'Layanan belum tersedia. Permintaan belum dikirim.',
                  style: TextStyle(color: clay),
                ),
            ],
          ),
        ),
      ),
      if (!reset)
        TextButton(
          onPressed: () => context.push('/akun/reset'),
          child: const Text('Lupa kata sandi?'),
        ),
      Entry(
        Icons.link,
        'Lihat cara menyambungkan ruang',
        () => context.push('/pairing'),
      ),
      Entry(
        Icons.auto_stories_outlined,
        'Jelajahi jurnal contoh',
        () => context.push('/contoh'),
      ),
    ]);
  }
}

class Pairing extends StatefulWidget {
  const Pairing({super.key});
  @override
  State<Pairing> createState() => _PairingState();
}

class _PairingState extends State<Pairing> {
  bool join = false;
  String code = '';
  String? status;
  @override
  Widget build(BuildContext context) => PaperPage('Ruang untuk dua', [
    const Postcard(),
    const Text('Hubungkan dua akun melalui undangan pribadi sekali pakai.'),
    gap,
    Wrap(
      spacing: 8,
      children: [
        for (final mode in [false, true])
          ChoiceChip(
            label: Text(mode ? 'Masukkan kode' : 'Buat kode'),
            selected: join == mode,
            onSelected: (_) => setState(() {
              join = mode;
              status = null;
            }),
          ),
      ],
    ),
    gap,
    if (join) ...[
      TextField(
        decoration: const InputDecoration(labelText: 'Kode undangan'),
        onChanged: (v) => code = v.trim(),
      ),
      gap,
    ],
    FilledButton(
      onPressed: () => setState(
        () => status = join && code.isEmpty ? 'Masukkan kode undangan.' : 'Layanan pairing belum terhubung. Belum ada ruang yang disambungkan.',
      ),
      child: Text(join ? 'Periksa undangan' : 'Buat undangan'),
    ),
    if (status != null) ...[gap, Text(status!)],
    Entry(
      Icons.auto_stories_outlined,
      'Buka contoh ruang',
      () => context.push('/contoh'),
    ),
  ]);
}
