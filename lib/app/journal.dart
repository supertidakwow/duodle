import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'paper_widgets.dart';
import 'postcard.dart';
import 'theme/app_theme.dart';
import 'journal_privacy.dart';
import 'memories.dart';
import 'drawing.dart';

String dateLabel(DateTime value) =>
    DateFormat('d MMMM yyyy', 'id').format(value);

class Journal extends StatefulWidget {
  const Journal({super.key});
  @override
  State<Journal> createState() => _JournalState();
}

class _JournalState extends State<Journal> {
  int tab = 0;
  String name = 'Kamu';
  DateTime start = DateTime.now().subtract(const Duration(days: 248));
  String? mood;
  String moodNote = '';
  DateTime? updated;
  bool notifications = false, preview = false;
  final letters = <(String, DateTime)>[];
  String draft = '';
  final album = Album();
  final drawings = <Drawing>[];
  Future<void> chooseMood() async {
    final choice = await openDialog<(String?, String)>(
      context,
      MoodPage(mood, moodNote),
    );
    if (mounted && choice != null) {
      setState(() {
        mood = choice.$1;
        moodNote = choice.$2;
        updated = DateTime.now();
      });
    }
  }

  Future<void> settings() async {
    final leave = await open<bool>(
      context,
      StatefulBuilder(
        builder: (c, refresh) => PaperPage('Pengaturan', [
          const Section('Notifikasi contoh'),
          SwitchListTile(
            title: const Text('Pengingat jurnal'),
            value: notifications,
            onChanged: (v) => refresh(() => notifications = v),
          ),
          SwitchListTile(
            title: const Text('Tampilkan cuplikan'),
            value: preview,
            onChanged: notifications ? (v) => refresh(() => preview = v) : null,
          ),
          Entry(Icons.lock_outline, 'Privasi', () => open(c, const Privacy())),
          const Divider(),
          Entry(Icons.logout, 'Akhiri sesi contoh', () async {
            if (await confirm(
                  c,
                  'Tutup contoh?',
                  'Semua perubahan sesi ini akan dihapus.',
                ) &&
                c.mounted) {
              Navigator.pop(c, true);
            }
          }),
        ]),
      ),
    );
    if (leave == true && mounted) context.go('/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'duodle.',
          style: script.copyWith(fontSize: 34, fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text('Jurnal contoh', style: TextStyle(color: muted)),
          ),
        ],
      ),
      body: switch (tab) {
        0 => PageBody([
          Text(
            DateFormat('EEEE, d MMMM', 'id').format(now),
            style: const TextStyle(color: muted),
          ),
          Heading('Halo, $name!'),
          gap,
          Paper(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Postcard(),
                Text(
                  '$days hari bersama',
                  style: script.copyWith(fontSize: 38),
                ),
                Text('Sejak ${dateLabel(start)}'),
              ],
            ),
            color: DuodleTheme.creamCard,
          ),
          const Section('Suasana hari ini'),
          Paper(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Entry(
                  Icons.wb_sunny_outlined,
                  mood ?? 'Pilih suasana hatimu',
                  chooseMood,
                  detail: updated != null && mood != null
                      ? 'Diperbarui ${DateFormat.Hm().format(updated!)}'
                      : null,
                ),
                if (moodNote.isNotEmpty) Text(moodNote),
                const Divider(),
                const Text('Pasangan · Belum berbagi hari ini'),
              ],
            ),
          ),
          const Section('Kotak surat'),
          Entry(
            Icons.mail_outline,
            'Surat kecil',
            () => open(context, LettersPage(letters, draft, (v) => draft = v)),
            detail: 'Tulis dan baca surat di jurnal ini.',
          ),
        ]),
        1 => Memories(album),
        2 => DoodleGallery(drawings),
        3 => LettersPage(letters, draft, (v) => draft = v),
        _ => PageBody([
          const Heading('Tentang kita'),
          gap,
          Paper(
            Column(
              children: [
                const Icon(Icons.people_outline, size: 52, color: ink),
                smallGap,
                Text(
                  '$name & pasangan',
                  textAlign: TextAlign.center,
                  style: script.copyWith(fontSize: 33),
                ),
              ],
            ),
            color: sage,
          ),
          const Section('Profil contoh'),
          Entry(Icons.person_outline, 'Nama panggilan', () async {
            final v = await editText(context, 'Nama panggilan', initial: name);
            if (mounted && v != null) setState(() => name = v);
          }, detail: name),
          Entry(Icons.calendar_today_outlined, 'Tanggal mulai', () async {
            final d = await showDatePicker(
              context: context,
              initialDate: start,
              firstDate: DateTime(1900),
              lastDate: now,
            );
            if (mounted && d != null) setState(() => start = d);
          }, detail: dateLabel(start)),
          const Divider(),
          Entry(
            Icons.link,
            'Undangan pasangan',
            () => context.push('/pairing'),
          ),
          Entry(Icons.tune, 'Pengaturan & privasi', settings),
        ]),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.cottage_outlined),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            label: 'Kenangan',
          ),
          NavigationDestination(
            icon: Icon(Icons.draw_outlined),
            label: 'Coretan',
          ),
          NavigationDestination(icon: Icon(Icons.mail_outline), label: 'Surat'),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Kita',
          ),
        ],
      ),
    );
  }
}

const moods = {
  'Senang': Icons.sentiment_very_satisfied,
  'Tenang': Icons.spa_outlined,
  'Biasa': Icons.sentiment_neutral,
  'Sedih': Icons.water_drop_outlined,
  'Lelah': Icons.bedtime_outlined,
  'Rindu': Icons.favorite_border,
};

class MoodPage extends StatefulWidget {
  final String? initial;
  final String note;
  const MoodPage(this.initial, this.note, {super.key});
  @override
  State<MoodPage> createState() => _MoodState();
}

class _MoodState extends State<MoodPage> {
  late String? selected = widget.initial;
  late String note = widget.note;
  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: sheet,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bagaimana harimu?', style: script.copyWith(fontSize: 32)),
          const SizedBox(height: 16),
    Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (final m in moods.entries)
          ChoiceChip(
            avatar: Icon(m.value, size: 20),
            label: Text(m.key),
            selected: selected == m.key,
            onSelected: (_) => setState(() => selected = m.key),
          ),
      ],
    ),
    gap,
    TextFormField(
      initialValue: note,
      maxLength: 280,
      maxLines: 3,
      decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
      onChanged: (v) => note = v,
    ),
    gap,
    FilledButton(
      onPressed: selected == null
          ? null
          : () => Navigator.pop(context, (selected, note.trim())),
      child: const Text('Simpan suasana hati'),
    ),
    if (widget.initial != null)
      TextButton(
        onPressed: () => Navigator.pop(context, (null, '')),
        child: const Text('Hapus suasana hati'),
      ),
        ],
      ),
    ),
  );
}

class LettersPage extends StatefulWidget {
  final List<(String, DateTime)> letters;
  final String initial;
  final ValueChanged<String> onDraft;
  const LettersPage(this.letters, this.initial, this.onDraft, {super.key});
  @override
  State<LettersPage> createState() => _LettersState();
}

class _LettersState extends State<LettersPage> {
  late String draft = widget.initial;
  Future<void> compose() async {
    final result = await open<String>(
      context,
      Compose(draft, (v) {
        draft = v;
        widget.onDraft(v);
      }),
    );
    if (mounted) {
      setState(() {
        if (result != null) {
          widget.letters.insert(0, (result, DateTime.now()));
          draft = '';
          widget.onDraft('');
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => PaperPage('Surat kecil', [
    Paper(
      Column(
        children: [
          const Icon(Icons.markunread_mailbox_outlined, size: 54, color: clay),
          gap,
          Text(
            widget.letters.isEmpty
                ? 'Kotak surat masih kosong'
                : '${widget.letters.length} surat di jurnal ini',
            style: script.copyWith(fontSize: 29),
          ),
          gap,
          FilledButton.icon(
            onPressed: compose,
            icon: const Icon(Icons.edit_outlined),
            label: Text(draft.isEmpty ? 'Tulis surat' : 'Lanjutkan draf'),
          ),
        ],
      ),
      color: blush,
    ),
    for (final l in widget.letters)
      Entry(
        Icons.mail_outline,
        l.$1.split('\n').first.characters.take(40).toString(),
        () => open(
          context,
          PaperPage('Surat untukmu', [
            Text(dateLabel(l.$2)),
            gap,
            Paper(
              SelectableText(
                l.$1,
                style: const TextStyle(fontSize: 18, height: 1.6),
              ),
            ),
            gap,
            const Text('Tersimpan di sesi contoh'),
          ]),
        ),
        detail: dateLabel(l.$2),
      ),
  ]);
}

class Compose extends StatefulWidget {
  final String initial;
  final ValueChanged<String> changed;
  const Compose(this.initial, this.changed, {super.key});
  @override
  State<Compose> createState() => _ComposeState();
}

class _ComposeState extends State<Compose> {
  late String body = widget.initial;
  @override
  Widget build(BuildContext context) => PaperPage('Selembar surat', [
    TextFormField(
      initialValue: body,
      maxLines: 9,
      maxLength: 2000,
      decoration: const InputDecoration(
        labelText: 'Untukmu',
        alignLabelWithHint: true,
      ),
      onChanged: (v) {
        setState(() => body = v);
        widget.changed(v);
      },
    ),
    gap,
    const Text('Surat ini disimpan di sesi contoh.'),
    gap,
    FilledButton(
      onPressed: body.trim().isEmpty
          ? null
          : () => Navigator.pop(context, body.trim()),
      child: const Text('Simpan surat'),
    ),
  ]);
}
