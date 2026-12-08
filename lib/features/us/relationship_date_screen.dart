import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';

/// SC-16 / "Ubah tanggal hubungan": a focused date picker with a live
/// preview of the "bersama sejak" counter. Saving runs
/// `setRelationshipStart` and pops back to the origin (SRS: sukses/batal →
/// asal). Back or Batal never commits. When the change moves the counter the
/// user confirms the recalculation first.
class RelationshipDateScreen extends ConsumerStatefulWidget {
  const RelationshipDateScreen({super.key});

  @override
  ConsumerState<RelationshipDateScreen> createState() =>
      _RelationshipDateScreenState();
}

class _RelationshipDateScreenState
    extends ConsumerState<RelationshipDateScreen> {
  DateTime? _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(sessionProvider).couple?.relationshipStartDate;
  }

  int _daysFrom(DateTime? date) {
    if (date == null) return 0;
    final now = DateTime.now();
    final startDay = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    // FR-07: calendar-day counter, start day = day 0.
    return today.difference(startDay).inDays;
  }

  Future<void> _pick() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
      helpText: 'Kapan kalian mulai?',
    );
    if (picked != null) setState(() => _draft = picked);
  }

  Future<void> _save() async {
    final date = _draft;
    if (date == null || _saving) return;
    final current = ref.read(sessionProvider).couple?.relationshipStartDate;
    // Confirm only when the saved counter would actually change.
    if (current == null || _daysFrom(current) != _daysFrom(date)) {
      final ok = await ConfirmationDialog.show(
        context,
        title: 'Ubah tanggal bersama?',
        message: 'Tanggal bersama akan dihitung ulang.',
        confirmLabel: 'Simpan',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    await ref.read(sessionProvider.notifier).setRelationshipStart(date);
    if (!mounted) return;
    popOrGo(context, '/us');
  }

  @override
  Widget build(BuildContext context) {
    final date = _draft;
    final days = _daysFrom(date);
    final dateText = date == null
        ? 'Belum ditentukan'
        : DateFormat('d MMMM yyyy', 'id').format(date);

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          // Cancel: pop without saving (SC-16 batal → asal).
          onPressed: () => popOrGo(context, '/us'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Mulai bersama'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tanggal ini menggerakkan counter hari bersama di Beranda. '
                'Pilih hari pertama kalian berdua.',
                style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
              ),
              const SizedBox(height: DuodleTheme.l),
              PaperCard(
                onTap: _pick,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.event_outlined,
                            size: 18, color: DuodleTheme.primary),
                        const SizedBox(width: DuodleTheme.s),
                        Text('Tanggal mulai', style: DuodleTheme.listTitle),
                        const Spacer(),
                        Text(
                          date == null ? 'Pilih tanggal' : 'Ubah',
                          style: DuodleTheme.listTitle.copyWith(
                              color: DuodleTheme.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: DuodleTheme.m),
                    Text(
                      dateText,
                      style: TextStyle(
                        fontFamily: DuodleTheme.fontDisplay,
                        fontSize: 26,
                        color: date == null
                            ? DuodleTheme.muted
                            : DuodleTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DuodleTheme.l),
              // Live preview of the counter the room will show after saving.
              PaperCard(
                variant: PaperCardVariant.note,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pratinjau', style: DuodleTheme.listSubtitle),
                          const SizedBox(height: 2),
                          Text(
                            date == null
                                ? 'Counter belum bisa dihitung'
                                : '$days hari bersama',
                            style: DuodleTheme.h2,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.hourglass_bottom_rounded,
                      size: 28,
                      color: DuodleTheme.peach,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DuodleTheme.xl),
              DoodleButton(
                label: 'Simpan',
                expanded: true,
                loading: _saving,
                onPressed: date == null || _saving ? null : _save,
              ),
              const SizedBox(height: DuodleTheme.s),
              DoodleButton(
                label: 'Batal',
                variant: DoodleButtonVariant.text,
                expanded: true,
                onPressed: _saving ? null : () => popOrGo(context, '/us'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
