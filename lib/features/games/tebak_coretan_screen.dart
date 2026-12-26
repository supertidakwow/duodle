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
  drawerCurtain,
  draw,
  guesserCurtain,
  guess,
  reveal,
  summary,
}

class _RoundRecord {
  const _RoundRecord({
    required this.drawerName,
    required this.prompt,
    required this.strokes,
    required this.matched,
  });

  final String drawerName;
  final String prompt;
  final List<SketchStroke> strokes;
  final bool matched;
}

/// Tebak Coretan: 1-phone pass-and-play sketch-and-guess for paired couples.
class TebakCoretanScreen extends ConsumerStatefulWidget {
  const TebakCoretanScreen({super.key});

  @override
  ConsumerState<TebakCoretanScreen> createState() => _TebakCoretanScreenState();
}

class _TebakCoretanScreenState extends ConsumerState<TebakCoretanScreen> {
  static const _roundBatch = 5;
  static const _fastSeconds = 30;

  _Phase _phase = _Phase.setup;
  final Set<PromptPack> _selectedPacks = {...PromptPack.values};
  bool _fastMode = false;
  bool _noEraser = false;
  int _firstDrawer = 0; // 0 = current user, 1 = partner

  List<({PromptPack pack, String text})> _deck = const [];
  int _deckIndex = 0;
  ({PromptPack pack, String text})? _currentPrompt;
  String? _customPrompt;

  int _round = 0; // 0-based index
  int _targetRounds = _roundBatch;
  final List<SketchStroke> _strokes = [];
  final List<_RoundRecord> _history = [];
  bool _savedCurrent = false;
  bool _saving = false;

  Timer? _timer;
  int _secondsLeft = _fastSeconds;

  bool get _isUserDrawing => (_firstDrawer + _round) % 2 == 0;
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

  void _startTimerIfNeeded() {
    _stopTimer();
    if (!_fastMode) return;
    _secondsLeft = _fastSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _phase != _Phase.draw) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
          _phase = _Phase.guesserCurtain;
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
    _strokes.clear();
    _savedCurrent = false;
    _drawNextPrompt();
    setState(() => _phase = _Phase.drawerCurtain);
  }

  void _enterDraw() {
    setState(() => _phase = _Phase.draw);
    _startTimerIfNeeded();
  }

  void _finishDrawing() {
    if (_strokes.isEmpty) return;
    _stopTimer();
    setState(() => _phase = _Phase.guesserCurtain);
  }

  Future<void> _writeCustomPrompt() async {
    final text = await showCustomPromptDialog(context);
    if (!mounted || text == null) return;
    setState(() => _customPrompt = text);
  }

  Future<void> _saveCurrent() async {
    if (_savedCurrent || _saving || _strokes.isEmpty) return;
    setState(() => _saving = true);
    final ok = await saveGameDoodle(context, ref, _strokes);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _savedCurrent = true;
    });
  }

  void _stampRound({required bool matched, required String drawerName}) {
    _history.add(
      _RoundRecord(
        drawerName: drawerName,
        prompt: _activePrompt,
        strokes: _strokes
            .map(
              (s) => SketchStroke(
                points: List<Offset>.of(s.points),
                color: s.color,
                width: s.width,
              ),
            )
            .toList(),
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
      return const UnpairedGameScaffold(title: 'Tebak Coretan');
    }

    final myName = user.displayName;
    final partnerName = couple.partnerName ?? 'Pasangan';
    final drawerName = _isUserDrawing ? myName : partnerName;
    final guesserName = _isUserDrawing ? partnerName : myName;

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
        title: const Text('Tebak Coretan'),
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
              _Phase.setup => _buildSetup(myName, partnerName),
              _Phase.drawerCurtain => PassPhoneCurtain(
                badge: 'Ronde ${_round + 1} / $_targetRounds',
                headline: 'Berikan HP ke $drawerName',
                subtitle: 'Jangan biarkan $guesserName melihat soalnya!',
                ctaLabel: 'Lihat soal',
                onContinue: _enterDraw,
              ),
              _Phase.draw => _buildDraw(drawerName),
              _Phase.guesserCurtain => PassPhoneCurtain(
                badge: 'Ronde ${_round + 1} / $_targetRounds',
                headline: 'Serahkan HP ke $guesserName',
                subtitle: 'Jangan intip! Giliranmu menebak coretan $drawerName.',
                ctaLabel: 'Mulai tebak',
                onContinue: () => setState(() => _phase = _Phase.guess),
              ),
              _Phase.guess => _buildGuess(drawerName, guesserName),
              _Phase.reveal => _buildReveal(drawerName),
              _Phase.summary => _buildSummary(),
            },
          ],
        ),
      ),
    );
  }

  Widget _buildSetup(String myName, String partnerName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Satu menggambar petunjuk rahasia, satu lagi menebak langsung di satu HP.',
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
                subtitle: const Text('Kanvas otomatis ditutup saat waktu habis'),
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
        const SizedBox(height: DuodleTheme.l),
        Text('PENGGAMBAR PERTAMA', style: DuodleTheme.sectionLabel),
        const SizedBox(height: DuodleTheme.s),
        Wrap(
          spacing: DuodleTheme.s,
          runSpacing: DuodleTheme.s,
          children: [
            ChoiceChip(
              label: Text(myName),
              selected: _firstDrawer == 0,
              onSelected: (_) => setState(() => _firstDrawer = 0),
            ),
            ChoiceChip(
              label: Text(partnerName),
              selected: _firstDrawer == 1,
              onSelected: (_) => setState(() => _firstDrawer = 1),
            ),
          ],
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

  Widget _buildDraw(String drawerName) {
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
              'Ronde ${_round + 1}/$_targetRounds · $drawerName',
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
          ),
        ),
        const SizedBox(height: DuodleTheme.m),
        DoodlePad(
          strokes: _strokes,
          allowErase: !_noEraser,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: DuodleTheme.l),
        DoodleButton(
          label: 'Selesai gambar',
          expanded: true,
          onPressed: _strokes.isEmpty ? null : _finishDrawing,
        ),
      ],
    );
  }

  Widget _buildGuess(String drawerName, String guesserName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Giliran $guesserName menebak gambar $drawerName',
          style: DuodleTheme.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: DuodleTheme.m),
        StrokeReplayCanvas(strokes: _strokes),
        const SizedBox(height: DuodleTheme.l),
        Text(
          'Tebak langsung dengan suara!',
          style: DuodleTheme.title,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: DuodleTheme.m),
        DoodleButton(
          label: 'Buka jawaban',
          expanded: true,
          onPressed: () => setState(() => _phase = _Phase.reveal),
        ),
      ],
    );
  }

  Widget _buildReveal(String drawerName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
            child: child,
          ),
          child: PaperCard(
            key: ValueKey(_activePrompt),
            variant: PaperCardVariant.note,
            padding: const EdgeInsets.all(DuodleTheme.l),
            child: Column(
              children: [
                Text('Jawabannya', style: DuodleTheme.caption),
                const SizedBox(height: DuodleTheme.xs),
                Text(
                  _activePrompt,
                  style: DuodleTheme.h2,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: DuodleTheme.m),
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: DuodleTheme.sheet,
              borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
              border: Border.all(color: DuodleTheme.line, width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DuodleTheme.cardRadius - 1),
              child: CustomPaint(
                painter: SketchPainter(
                  strokes: _strokes,
                  background: DuodleTheme.sheet,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: DuodleTheme.m),
        DoodleButton(
          label: _savedCurrent ? 'Sudah tersimpan' : 'Simpan ke Coretan',
          icon: _savedCurrent ? Icons.check_rounded : Icons.bookmark_outline,
          variant: DoodleButtonVariant.secondary,
          loading: _saving,
          expanded: true,
          onPressed: (_savedCurrent || _strokes.isEmpty) ? null : _saveCurrent,
        ),
        const SizedBox(height: DuodleTheme.l),
        Text(
          'Bagaimana tebakannya?',
          style: DuodleTheme.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: DuodleTheme.s),
        DoodleButton(
          label: 'Pas banget!',
          expanded: true,
          onPressed: () => _stampRound(matched: true, drawerName: drawerName),
        ),
        const SizedBox(height: DuodleTheme.s),
        DoodleButton(
          label: 'Ngawur tapi lucu!',
          variant: DoodleButtonVariant.secondary,
          expanded: true,
          onPressed: () => _stampRound(matched: false, drawerName: drawerName),
        ),
      ],
    );
  }

  Widget _buildSummary() {
    final matchedCount = _history.where((r) => r.matched).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaperCard(
          variant: PaperCardVariant.note,
          padding: const EdgeInsets.all(DuodleTheme.l),
          child: Column(
            children: [
              Text('Ringkasan Sesi', style: DuodleTheme.caption),
              const SizedBox(height: DuodleTheme.xs),
              Text(
                '$matchedCount dari ${_history.length} tepat!',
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: DuodleTheme.line),
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.chipRadius,
                        ),
                      ),
                      child: CustomPaint(
                        painter: SketchPainter(
                          strokes: record.strokes,
                          background: DuodleTheme.sheet,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: DuodleTheme.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(record.prompt, style: DuodleTheme.title),
                      const SizedBox(height: 2),
                      Text(
                        'Digambar ${record.drawerName}',
                        style: DuodleTheme.caption,
                      ),
                      const SizedBox(height: DuodleTheme.xs),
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
                          record.matched ? 'Pas banget!' : 'Ngawur tapi lucu!',
                          style: DuodleTheme.caption,
                        ),
                      ),
                    ],
                  ),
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
