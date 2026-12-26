import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';
import '../doodle/doodle_screens.dart' show SketchPainter, SketchStroke;
import 'game_prompts.dart';
import 'game_shared.dart';

enum _Phase {
  setup,
  p1Curtain,
  p1Draw,
  p2Curtain,
  p2Draw,
  reveal,
  summary,
}

class _TelepatiRecord {
  const _TelepatiRecord({
    required this.prompt,
    required this.p1Strokes,
    required this.p2Strokes,
    required this.matched,
  });

  final String prompt;
  final List<SketchStroke> p1Strokes;
  final List<SketchStroke> p2Strokes;
  final bool matched;
}

/// Telepati Coretan: both players draw the same prompt blind, then compare
/// side-by-side to see how in-sync ("sehati") they are.
class TelepatiCoretanScreen extends ConsumerStatefulWidget {
  const TelepatiCoretanScreen({super.key});

  @override
  ConsumerState<TelepatiCoretanScreen> createState() =>
      _TelepatiCoretanScreenState();
}

class _TelepatiCoretanScreenState extends ConsumerState<TelepatiCoretanScreen> {
  static const _roundBatch = 5;
  static const _fastSeconds = 30;

  _Phase _phase = _Phase.setup;
  final Set<PromptPack> _selectedPacks = {...PromptPack.values};
  bool _fastMode = false;
  bool _noEraser = false;

  List<({PromptPack pack, String text})> _deck = const [];
  int _deckIndex = 0;
  ({PromptPack pack, String text})? _currentPrompt;
  String? _customPrompt;

  int _round = 0;
  int _targetRounds = _roundBatch;
  final List<SketchStroke> _p1Strokes = [];
  final List<SketchStroke> _p2Strokes = [];
  final List<_TelepatiRecord> _history = [];
  bool _savedCurrent = false;
  bool _saving = false;

  Timer? _timer;
  int _secondsLeft = _fastSeconds;

  String get _activePrompt => _customPrompt ?? _currentPrompt?.text ?? '';

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _startTimerIfNeeded(_Phase targetPhase, _Phase nextPhase) {
    _stopTimer();
    if (!_fastMode) return;
    _secondsLeft = _fastSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _phase != targetPhase) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
          _phase = nextPhase;
        });
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _drawNextPrompt() {
    if (_deck.isEmpty || _deckIndex >= _deck.length) {
      _deck = shuffledPrompts(_selectedPacks);
      _deckIndex = 0;
    }
    _currentPrompt = _deck[_deckIndex++];
    _customPrompt = null;
  }

  void _startGame() {
    _deck = shuffledPrompts(_selectedPacks);
    _deckIndex = 0;
    _history.clear();
    _round = 0;
    _targetRounds = _roundBatch;
    _beginRound();
  }

  void _beginRound() {
    _stopTimer();
    _p1Strokes.clear();
    _p2Strokes.clear();
    _savedCurrent = false;
    _drawNextPrompt();
    setState(() => _phase = _Phase.p1Curtain);
  }

  Future<void> _writeCustomPrompt() async {
    final text = await showCustomPromptDialog(context);
    if (!mounted || text == null) return;
    setState(() => _customPrompt = text);
  }

  Future<void> _saveCurrent() async {
    if (_savedCurrent || _saving || _p1Strokes.isEmpty) return;
    setState(() => _saving = true);
    final ok = await saveGameDoodle(context, ref, _p1Strokes);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _savedCurrent = true;
    });
  }

  void _stampRound({required bool matched}) {
    _history.add(
      _TelepatiRecord(
        prompt: _activePrompt,
        p1Strokes: _cloneStrokes(_p1Strokes),
        p2Strokes: _cloneStrokes(_p2Strokes),
        matched: matched,
      ),
    );
    _round++;
    if (_round >= _targetRounds) {
      setState(() => _phase = _Phase.summary);
    } else {
      _beginRound();
    }
  }

  List<SketchStroke> _cloneStrokes(List<SketchStroke> source) => source
      .map(
        (s) => SketchStroke(
          points: List<Offset>.of(s.points),
          color: s.color,
          width: s.width,
        ),
      )
      .toList();

  void _continueMoreRounds() {
    _targetRounds += _roundBatch;
    _beginRound();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;
    if (user == null || couple == null || !session.isPaired) {
      return const UnpairedGameScaffold(title: 'Telepati Coretan');
    }

    final myName = user.displayName;
    final partnerName = couple.partnerName ?? 'Pasangan';

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () {
            _stopTimer();
            popOrGo(context, '/us/games');
          },
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Telepati Coretan'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            switch (_phase) {
              _Phase.setup => _buildSetup(),
              _Phase.p1Curtain => PassPhoneCurtain(
                badge: 'Ronde ${_round + 1} / $_targetRounds',
                headline: 'Giliran $myName dulu',
                subtitle:
                    'Gambar soal yang muncul tanpa dilihat $partnerName.',
                ctaLabel: 'Mulai gambar',
                onContinue: () {
                  setState(() => _phase = _Phase.p1Draw);
                  _startTimerIfNeeded(_Phase.p1Draw, _Phase.p2Curtain);
                },
              ),
              _Phase.p1Draw => _buildDraw(
                playerName: myName,
                strokes: _p1Strokes,
                allowPromptEdit: true,
                ctaLabel: 'Selesai gambar',
                onDone: () {
                  if (_p1Strokes.isEmpty) return;
                  _stopTimer();
                  setState(() => _phase = _Phase.p2Curtain);
                },
              ),
              _Phase.p2Curtain => PassPhoneCurtain(
                badge: 'Ronde ${_round + 1} / $_targetRounds',
                headline: 'Serahkan HP ke $partnerName',
                subtitle:
                    'Jangan intip gambar $myName! Gambar soal yang sama versimu.',
                ctaLabel: 'Mulai gambar',
                onContinue: () {
                  setState(() => _phase = _Phase.p2Draw);
                  _startTimerIfNeeded(_Phase.p2Draw, _Phase.reveal);
                },
              ),
              _Phase.p2Draw => _buildDraw(
                playerName: partnerName,
                strokes: _p2Strokes,
                allowPromptEdit: false,
                ctaLabel: 'Buka perbandingan',
                onDone: () {
                  if (_p2Strokes.isEmpty) return;
                  _stopTimer();
                  setState(() => _phase = _Phase.reveal);
                },
              ),
              _Phase.reveal => _buildReveal(myName, partnerName),
              _Phase.summary => _buildSummary(myName, partnerName),
            },
          ],
        ),
      ),
    );
  }

  Widget _buildSetup() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kalian berdua menggambar soal yang sama tanpa mengintip, lalu bandingkan hasilnya!',
          style: DuodleTheme.body.copyWith(color: DuodleTheme.muted),
        ),
        const SizedBox(height: DuodleTheme.l),
        Text('PAKET SOAL', style: DuodleTheme.sectionLabel),
        const SizedBox(height: DuodleTheme.s),
        Wrap(
          spacing: DuodleTheme.s,
          runSpacing: DuodleTheme.s,
          children: [
            for (final pack in PromptPack.values)
              FilterChip(
                label: Text(pack.label),
                selected: _selectedPacks.contains(pack),
                selectedColor: pack.tint,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedPacks.add(pack);
                    } else if (_selectedPacks.length > 1) {
                      _selectedPacks.remove(pack);
                    }
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: DuodleTheme.l),
        Text('VARIASI SERU', style: DuodleTheme.sectionLabel),
        const SizedBox(height: DuodleTheme.s),
        PaperCard(
          padding: const EdgeInsets.symmetric(
            horizontal: DuodleTheme.m,
            vertical: DuodleTheme.xs,
          ),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mode Cepat 30 detik'),
                subtitle: const Text('Biar lebih spontan dan lucu'),
                value: _fastMode,
                onChanged: (v) => setState(() => _fastMode = v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tanpa Hapus'),
                subtitle: const Text('Sembunyikan tombol undo & bersihkan'),
                value: _noEraser,
                onChanged: (v) => setState(() => _noEraser = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: DuodleTheme.xl),
        DoodleButton(
          label: 'Mulai $_roundBatch ronde',
          expanded: true,
          onPressed: _startGame,
        ),
      ],
    );
  }

  Widget _buildDraw({
    required String playerName,
    required List<SketchStroke> strokes,
    required bool allowPromptEdit,
    required String ctaLabel,
    required VoidCallback onDone,
  }) {
    final pack = _currentPrompt?.pack;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: DuodleTheme.s,
          runSpacing: DuodleTheme.xs,
          children: [
            Text(
              'Ronde ${_round + 1}/$_targetRounds · $playerName',
              style: DuodleTheme.caption,
            ),
            if (_fastMode)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DuodleTheme.m,
                  vertical: DuodleTheme.xs,
                ),
                decoration: BoxDecoration(
                  color: _secondsLeft <= 10
                      ? DuodleTheme.blush
                      : DuodleTheme.butterCard,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_secondsLeft dtk',
                  style: DuodleTheme.caption.copyWith(
                    color: _secondsLeft <= 10
                        ? DuodleTheme.error
                        : DuodleTheme.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: DuodleTheme.s),
        PaperCard(
          variant: PaperCardVariant.note,
          padding: const EdgeInsets.all(DuodleTheme.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _customPrompt != null
                    ? 'Soal sendiri'
                    : (pack?.label ?? 'Soal'),
                style: DuodleTheme.caption,
              ),
              const SizedBox(height: DuodleTheme.xs),
              Text(_activePrompt, style: DuodleTheme.h2),
              if (allowPromptEdit) ...[
                const SizedBox(height: DuodleTheme.s),
                Wrap(
                  spacing: DuodleTheme.s,
                  runSpacing: DuodleTheme.xs,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setState(_drawNextPrompt),
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Acak soal'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _writeCustomPrompt,
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Tulis sendiri'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: DuodleTheme.m),
        DoodlePad(
          key: ValueKey(allowPromptEdit ? 'p1' : 'p2'),
          strokes: strokes,
          allowErase: !_noEraser,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: DuodleTheme.l),
        DoodleButton(
          label: ctaLabel,
          expanded: true,
          onPressed: strokes.isEmpty ? null : onDone,
        ),
      ],
    );
  }

  Widget _buildReveal(String myName, String partnerName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaperCard(
          variant: PaperCardVariant.note,
          padding: const EdgeInsets.all(DuodleTheme.m),
          child: Column(
            children: [
              Text('Soal bersama', style: DuodleTheme.caption),
              const SizedBox(height: DuodleTheme.xs),
              Text(
                _activePrompt,
                style: DuodleTheme.h2,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: DuodleTheme.m),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _PolaroidCard(label: myName, strokes: _p1Strokes)),
            const SizedBox(width: DuodleTheme.m),
            Expanded(
              child: _PolaroidCard(label: partnerName, strokes: _p2Strokes),
            ),
          ],
        ),
        const SizedBox(height: DuodleTheme.m),
        DoodleButton(
          label: _savedCurrent ? 'Sudah tersimpan' : 'Simpan ke Coretan',
          icon: _savedCurrent ? Icons.check_rounded : Icons.bookmark_outline,
          variant: DoodleButtonVariant.secondary,
          loading: _saving,
          expanded: true,
          onPressed: (_savedCurrent || _p1Strokes.isEmpty) ? null : _saveCurrent,
        ),
        const SizedBox(height: DuodleTheme.l),
        Text(
          'Seberapa mirip pikiran kalian?',
          style: DuodleTheme.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: DuodleTheme.s),
        DoodleButton(
          label: 'Sehati banget!',
          expanded: true,
          onPressed: () => _stampRound(matched: true),
        ),
        const SizedBox(height: DuodleTheme.s),
        DoodleButton(
          label: 'Beda alam!',
          variant: DoodleButtonVariant.secondary,
          expanded: true,
          onPressed: () => _stampRound(matched: false),
        ),
      ],
    );
  }

  Widget _buildSummary(String myName, String partnerName) {
    final sehati = _history.where((r) => r.matched).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaperCard(
          variant: PaperCardVariant.note,
          padding: const EdgeInsets.all(DuodleTheme.l),
          child: Column(
            children: [
              Text('Hasil Telepati', style: DuodleTheme.caption),
              const SizedBox(height: DuodleTheme.xs),
              Text(
                'Skor Sehati: $sehati dari ${_history.length}',
                style: DuodleTheme.h2,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: DuodleTheme.l),
        for (final record in _history) ...[
          PaperCard(
            padding: const EdgeInsets.all(DuodleTheme.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: DuodleTheme.s,
                  runSpacing: DuodleTheme.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(record.prompt, style: DuodleTheme.title),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DuodleTheme.s,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: record.matched
                            ? DuodleTheme.oliveCard
                            : DuodleTheme.blush,
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.chipRadius,
                        ),
                      ),
                      child: Text(
                        record.matched ? 'Sehati banget!' : 'Beda alam!',
                        style: DuodleTheme.caption,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DuodleTheme.s),
                Row(
                  children: [
                    Expanded(
                      child: _PolaroidCard(
                        label: myName,
                        strokes: record.p1Strokes,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: DuodleTheme.s),
                    Expanded(
                      child: _PolaroidCard(
                        label: partnerName,
                        strokes: record.p2Strokes,
                        compact: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: DuodleTheme.s),
        ],
        const SizedBox(height: DuodleTheme.l),
        DoodleButton(
          label: 'Lanjut main (+$_roundBatch ronde)',
          expanded: true,
          onPressed: _continueMoreRounds,
        ),
        const SizedBox(height: DuodleTheme.s),
        DoodleButton(
          label: 'Selesai',
          variant: DoodleButtonVariant.secondary,
          expanded: true,
          onPressed: () => popOrGo(context, '/us/games'),
        ),
      ],
    );
  }
}

class _PolaroidCard extends StatelessWidget {
  const _PolaroidCard({
    required this.label,
    required this.strokes,
    this.compact = false,
  });

  final String label;
  final List<SketchStroke> strokes;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? DuodleTheme.xs : DuodleTheme.s),
      decoration: BoxDecoration(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
        border: Border.all(color: DuodleTheme.line),
      ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
              child: CustomPaint(
                painter: SketchPainter(
                  strokes: strokes,
                  background: DuodleTheme.sheet,
                ),
              ),
            ),
          ),
          const SizedBox(height: DuodleTheme.xs),
          Text(
            label,
            style: DuodleTheme.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
