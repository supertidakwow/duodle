import 'package:material_ui/material_ui.dart';

import 'paper_widgets.dart';
import 'theme/app_theme.dart';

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
