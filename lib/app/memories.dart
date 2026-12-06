import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'journal.dart' show dateLabel;
import 'paper_widgets.dart';
import 'theme/app_theme.dart';

typedef Memory = ({Uint8List photo, String caption, DateTime date});

class Album {
  final memories = <Memory>[];
  final events = <DateTime, List<String>>{};
  final plans = <(String, bool)>[];
}

class Memories extends StatefulWidget {
  final Album album;
  const Memories(this.album, {super.key});
  @override
  State<Memories> createState() => _MemoriesState();
}

class _MemoriesState extends State<Memories> {
  Future<void> add() async {
    final m = await open<Memory>(context, const AddMemory());
    if (mounted && m != null) {
      setState(() => widget.album.memories.insert(0, m));
    }
  }

  @override
  Widget build(BuildContext context) => PageBody([
    Row(
      children: [
        const Expanded(child: Heading('Kenangan')),
        IconButton.filled(
          tooltip: 'Tambah kenangan',
          onPressed: add,
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    Text(
      '${widget.album.memories.length} foto · ${widget.album.plans.length} rencana',
      style: const TextStyle(color: muted),
    ),
    gap,
    Wrap(
      spacing: 8,
      children: [
        const ChoiceChip(label: Text('Timeline'), selected: true),
        ActionChip(
          label: const Text('Kalender'),
          onPressed: () => open(context, CalendarPage(widget.album)),
        ),
        ActionChip(
          label: const Text('Bucket list'),
          onPressed: () => open(context, Plans(widget.album)),
        ),
      ],
    ),
    gap,
    if (widget.album.memories.isEmpty)
      const Paper(
        Column(
          children: [
            Icon(Icons.add_photo_alternate_outlined, size: 48),
            gap,
            Text('Belum ada foto di album ini.'),
          ],
        ),
        color: DuodleTheme.oliveCard,
      ),
    gap,
    FilledButton.icon(
      onPressed: add,
      icon: const Icon(Icons.add),
      label: const Text('Tambah kenangan'),
    ),
    for (final m in widget.album.memories) ...[
      gap,
      InkWell(
        onTap: () => open(
          context,
          PaperPage('Kenangan', [
            Image.memory(m.photo),
            gap,
            Text(m.caption),
            Text(dateLabel(m.date)),
          ]),
        ),
        child: Paper(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.memory(
                m.photo,
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
              ),
              gap,
              Text(m.caption, style: script.copyWith(fontSize: 28)),
              Text(dateLabel(m.date)),
            ],
          ),
        ),
      ),
    ],
  ]);
}

class AddMemory extends StatefulWidget {
  const AddMemory({super.key});
  @override
  State<AddMemory> createState() => _AddMemoryState();
}

class _AddMemoryState extends State<AddMemory> {
  Uint8List? bytes;
  String caption = '';
  String? error;
  bool picking = false;
  Future<void> pick() async {
    setState(() {
      picking = true;
      error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 82,
      );
      if (file == null) return;
      if (await file.length() > 5 * 1024 * 1024) {
        if (mounted) setState(() => error = 'Pilih foto di bawah 5 MB.');
        return;
      }
      final data = await file.readAsBytes();
      if (mounted) setState(() => bytes = data);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Foto belum bisa dibuka. Coba pilih kembali.');
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => PaperPage('Tambah kenangan', [
    Paper(
      Column(
        children: [
          if (bytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                bytes!,
                height: 300,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            )
          else
            const SizedBox(
              height: 240,
              child: Center(
                child: Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 56,
                  color: muted,
                ),
              ),
            ),
          gap,
          OutlinedButton(
            onPressed: picking ? null : pick,
            child: Text(bytes == null ? 'Pilih foto' : 'Ganti foto'),
          ),
        ],
      ),
    ),
    if (error != null) Text(error!),
    gap,
    TextField(
      onChanged: (v) => caption = v,
      maxLength: 280,
      decoration: const InputDecoration(labelText: 'Caption'),
    ),
    const Text(
      'Foto dipilih lewat Android Photo Picker. Duodle tidak mengakses seluruh galeri kalian.',
      style: TextStyle(fontSize: 12, color: muted, height: 1.6),
    ),
    gap,
    FilledButton(
      onPressed: bytes == null
          ? null
          : () => Navigator.pop(context, (
              photo: bytes!,
              caption: caption.trim(),
              date: DateTime.now(),
            )),
      child: const Text('Simpan kenangan'),
    ),
  ]);
}

class CalendarPage extends StatefulWidget {
  final Album album;
  const CalendarPage(this.album, {super.key});
  @override
  State<CalendarPage> createState() => _CalendarState();
}

class _CalendarState extends State<CalendarPage> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  @override
  Widget build(BuildContext context) {
    final events = widget.album.events[day] ?? [];
    return PaperPage('Kalender bersama', [
      Paper(
        CalendarDatePicker(
          initialDate: day,
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
          onDateChanged: (d) => setState(() => day = DateUtils.dateOnly(d)),
        ),
      ),
      gap,
      Wrap(
        spacing: 16,
        children: const [
          Text('● Agenda', style: TextStyle(color: clay, fontSize: 12)),
          Text('◇ Hari pilihan', style: TextStyle(color: muted, fontSize: 12)),
        ],
      ),
      Section(dateLabel(day)),
      if (events.isEmpty) const Text('Belum ada agenda.'),
      for (var i = 0; i < events.length; i++)
        Entry(Icons.event_note, events[i], () async {
          final value = await editText(
            context,
            'Edit agenda',
            initial: events[i],
          );
          if (mounted && value != null) setState(() => events[i] = value);
        }),
      gap,
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Tambah agenda'),
        onPressed: () async {
          final value = await editText(context, 'Agenda baru');
          if (mounted && value != null) {
            setState(() => (widget.album.events[day] ??= []).add(value));
          }
        },
      ),
    ]);
  }
}

class Plans extends StatefulWidget {
  final Album album;
  const Plans(this.album, {super.key});
  @override
  State<Plans> createState() => _PlansState();
}

class _PlansState extends State<Plans> {
  @override
  Widget build(BuildContext context) {
    final plans = widget.album.plans;
    final complete = plans.where((p) => p.$2).length;
    return PaperPage('Bucket list', [
      Text(
        '$complete dari ${plans.length} selesai',
        style: const TextStyle(color: muted, fontSize: 12),
      ),
      smallGap,
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: plans.isEmpty ? 0 : complete / plans.length,
          minHeight: 6,
          backgroundColor: line,
        ),
      ),
      gap,

      if (plans.isEmpty)
        const Paper(
          Text('Apa yang ingin kalian lakukan bersama?'),
          color: sage,
        ),
      for (var i = 0; i < plans.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Paper(
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text(plans[i].$1),
                    value: plans[i].$2,
                    onChanged: (v) =>
                        setState(() => plans[i] = (plans[i].$1, v ?? false)),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      final v = await editText(
                        context,
                        'Edit impian',
                        initial: plans[i].$1,
                      );
                      if (mounted && v != null) {
                        setState(() => plans[i] = (v, plans[i].$2));
                      }
                    } else if (await confirm(
                          context,
                          'Hapus impian?',
                          plans[i].$1,
                        ) &&
                        mounted) {
                      setState(() => plans.removeAt(i));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ],
            ),
            color: plans[i].$2 ? const Color(0xfff4e6d3) : sheet,
          ),
        ),
      gap,
      FilledButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Tambah impian'),
        onPressed: () async {
          final v = await editText(context, 'Impian baru');
          if (mounted && v != null) setState(() => plans.add((v, false)));
        },
      ),
    ]);
  }
}
