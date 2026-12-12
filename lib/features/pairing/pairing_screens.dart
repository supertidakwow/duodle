import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/mock_backend.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';

/// How often SC-07 asks the server whether the room has become active while
/// an invite is open (FR-02 TTL itself is server-owned: 15 minutes).
const _pollInterval = Duration(seconds: 3);

/// SC-08 → SC-09 hand-off. The router carries only a query parameter, so the
/// verified code lives here for the duration of the accept flow.
final enteredCodeProvider = StateProvider<String?>((ref) => null);

/// DS-03 Pairing / SC-06..SC-08 (P0, guard U) — ONE screen with two tabs.
///
/// "Buat kode" and "Masukkan kode" are tabs in a vanilla track, not separate
/// screens; the content swaps under the tab bar (pen DS-03). Outside the
/// shell: no navbar and no pairing-code strip (NAV-10). `/pairing/invite`
/// and `/pairing/join` remain valid as aliases that preselect a tab (the
/// bootstrap guard uses them, NAV-01).
class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key, this.initialTab = 0});

  /// 0 = Buat kode, 1 = Masukkan kode.
  final int initialTab;

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final inviteTab = _tab == 0;
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Head per DS-03, minus the back arrow: leaving this root
            // surface had nothing to pop to and only produced a dead tap.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      inviteTab ? 'Ajak pasanganmu' : 'Masukkan kode',
                      style: DuodleTheme.h1.copyWith(fontSize: 24),
                    ),
                  ),
                ],
              ),
            ),
            // The tab track: one screen, two tabs (pen DS-03 "Tabs").
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                0,
              ),
              child: Container(
                padding: const EdgeInsets.all(DuodleTheme.xs),
                decoration: BoxDecoration(
                  color: DuodleTheme.vanilla,
                  borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentTab(
                        label: 'Buat kode',
                        selected: inviteTab,
                        onTap: () => setState(() => _tab = 0),
                      ),
                    ),
                    const SizedBox(width: DuodleTheme.xs),
                    Expanded(
                      child: _SegmentTab(
                        label: 'Masukkan kode',
                        selected: !inviteTab,
                        onTap: () => setState(() => _tab = 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Both panes stay alive so the invite TTL keeps ticking while the
            // user peeks at the other tab (SC-07 polling continues).
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: const [CreateInviteScreen(), EnterCodeScreen()],
              ),
            ),
            // Browse first, pair later: partner-only screens gate themselves,
            // so looking around before the partner installs the app is safe.
            Padding(
              padding: const EdgeInsets.only(bottom: DuodleTheme.s),
              child: TextButton(
                onPressed: () => context.go('/home'),
                child: const Text('Lihat-lihat dulu'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// SC-07 pane "Buat kode" of [PairingScreen].
///
/// Resumes `sessionProvider.pendingInvite` when the bootstrap guard sent us
/// here, otherwise creates one invite on init. The code is spaced `XX XX XX`
/// in the system monospace face (§4.2), the TTL ticks every second, and the
/// pane polls the couple while the invite is open. Expiry offers
/// regeneration (registry: "expiry → regenerasi"); success hands the
/// destination back to the guard (NAV-01).
class CreateInviteScreen extends ConsumerStatefulWidget {
  const CreateInviteScreen({super.key});

  @override
  ConsumerState<CreateInviteScreen> createState() =>
      _CreateInviteScreenState();
}

class _CreateInviteScreenState extends ConsumerState<CreateInviteScreen> {
  Timer? _ticker;
  Timer? _poll;
  DateTime _now = DateTime.now();
  bool _creating = false;
  bool _cancelling = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(sessionProvider).pendingInvite == null) {
        _create();
      } else {
        _startTimers();
      }
    });
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _startTimers() {
    _stopTimers();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      if (_remaining <= Duration.zero) _stopTimers();
    });
    _poll = Timer.periodic(_pollInterval, (_) => _pollCouple());
  }

  void _stopTimers() {
    _ticker?.cancel();
    _poll?.cancel();
    _ticker = null;
    _poll = null;
  }

  Duration get _remaining {
    final invite = ref.read(sessionProvider).pendingInvite;
    if (invite == null) return Duration.zero;
    final left = invite.expiresAt.difference(_now);
    return left < Duration.zero ? Duration.zero : left;
  }

  /// Called once on init and again for "Buat kode baru" (expiry → regenerate).
  Future<void> _create() async {
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).createInvite();
      if (!mounted) return;
      _startTimers();
    } on PairingException catch (e) {
      if (mounted) setState(() => _error = _pairingMessage(e));
    } catch (_) {
      // NAV-01: a network failure is not a logout — retry in place.
      if (mounted) {
        setState(() => _error = 'Belum bisa membuat kode. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  /// SC-07 waiting state: while the invite is open we ask for the couple.
  /// Success is only claimed once the backend reports an active room.
  Future<void> _pollCouple() async {
    final session = ref.read(sessionProvider);
    if (session.pendingInvite == null || session.isPaired) return;
    try {
      await ref.read(sessionProvider.notifier).refreshCouple();
    } catch (_) {
      return; // transient: the next tick retries, no spinner, no logout.
    }
    if (!mounted) return;
    if (ref.read(sessionProvider).isPaired) {
      _stopTimers();
      // NAV-01: the guard sends an active couple to Beranda.
      context.go('/');
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _cancelling = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).cancelInvite();
      if (!mounted) return;
      _stopTimers();
      // SC-07: "cancel/revoke → SC-06".
      context.go('/pairing');
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Belum bisa membatalkan kode. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _copy(String code, {required bool forShare}) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          forShare
              ? 'Kode disalin — kirim ke pasanganmu lewat aplikasi lain.'
              : 'Kode disalin.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final invite = session.pendingInvite;
    final expired = invite != null && _remaining <= Duration.zero;
    final busy = _creating || _cancelling;

    // Pane of PairingScreen: the host owns head + tabs; only content lives
    // here.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        DuodleTheme.pageMargin,
        DuodleTheme.m,
        DuodleTheme.pageMargin,
        DuodleTheme.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
                'Minta pasangan memasukkan kode ini di perangkatnya. Kode '
                'hanya berlaku 15 menit dan sekali pakai.',
                style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
              ),
              const SizedBox(height: DuodleTheme.xl),
              if (session.isPaired)
                _connectingCard()
              else if (invite != null && !expired) ...[
                _codeCard(invite.code, invite.expiresAt),
                const SizedBox(height: DuodleTheme.l),
                _waitingCard(),
              ] else if (invite != null && expired)
                _expiredCard()
              else if (busy)
                _progressCard(_cancelling ? 'Membatalkan kode…' : 'Membuat kode…')
              else ...[
                _ErrorLine(message: _error ?? 'Kode belum bisa dibuat.'),
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Coba lagi',
                  expanded: true,
                  onPressed: _create,
                ),
              ],
              if (_error != null && invite != null && !session.isPaired) ...[
                const SizedBox(height: DuodleTheme.m),
                _ErrorLine(message: _error!),
              ],
              const SizedBox(height: DuodleTheme.xl),
              Text(
                'Kode hanya bisa dipakai sekali.',
                textAlign: TextAlign.center,
                style: DuodleTheme.caption,
              ),
        ],
      ),
    );
  }

  Widget _codeCard(String code, DateTime expiresAt) {
    final minutes = (_remaining.inSeconds / 60).ceil();
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('UNDANGAN UNTUK PASANGAN', style: DuodleTheme.sectionLabel),
          const SizedBox(height: DuodleTheme.m),
          Text(
            _spacedCode(code),
            style: DuodleTheme.mono.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: DuodleTheme.m),
          Text(
            'Berlaku sampai ${_clockLabel(expiresAt)} · sisa $minutes menit',
            style: DuodleTheme.mono.copyWith(
              fontSize: 14,
              color: DuodleTheme.inkMuted,
            ),
          ),
          const SizedBox(height: DuodleTheme.l),
          Row(
            children: [
              Expanded(
                child: DoodleButton(
                  label: 'Salin kode',
                  variant: DoodleButtonVariant.secondary,
                  icon: Icons.copy_outlined,
                  onPressed: () => _copy(code, forShare: false),
                ),
              ),
              const SizedBox(width: DuodleTheme.m),
              Expanded(
                child: DoodleButton(
                  label: 'Bagikan',
                  variant: DoodleButtonVariant.secondary,
                  icon: Icons.share_outlined,
                  // No share plugin in v0.3: the code is copied and the
                  // snackbar explains the manual hand-off, so the button is
                  // never dead.
                  onPressed: () => _copy(code, forShare: true),
                ),
              ),
            ],
          ),
          const SizedBox(height: DuodleTheme.m),
          DoodleButton(
            label: 'Batalkan',
            variant: DoodleButtonVariant.text,
            expanded: true,
            onPressed: _cancelling ? null : _cancel,
          ),
        ],
      ),
    );
  }

  Widget _waitingCard() {
    final offline = ref.watch(sessionProvider.select((s) => s.offline));
    return PaperCard(
      variant: PaperCardVariant.note,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            offline ? Icons.wifi_off_outlined : Icons.sync_outlined,
            size: 20,
            color: offline ? DuodleTheme.warning : DuodleTheme.primary,
          ),
          const SizedBox(width: DuodleTheme.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Menghubungkan ruang bersama…',
                    style: DuodleTheme.title),
                const SizedBox(height: DuodleTheme.xs),
                Text(
                  offline
                      ? 'Menunggu jaringan. Kami cek otomatis begitu koneksi '
                          'kembali.'
                      : 'Sebentar ya, kami mencocokkan kodenya.',
                  style: DuodleTheme.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectingCard() => _progressCard('Ruang kalian siap…');

  Widget _progressCard(String label) {
    return PaperCard(
      variant: PaperCardVariant.note,
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: DuodleTheme.primary,
            ),
          ),
          const SizedBox(width: DuodleTheme.m),
          Expanded(
            child: Text(label, style: DuodleTheme.title),
          ),
        ],
      ),
    );
  }

  Widget _expiredCard() {
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline,
                  size: 20, color: DuodleTheme.error),
              const SizedBox(width: DuodleTheme.s),
              Expanded(
                child: Text(
                  'Kode ini sudah kedaluwarsa',
                  style: DuodleTheme.title.copyWith(color: DuodleTheme.error),
                ),
              ),
            ],
          ),
          const SizedBox(height: DuodleTheme.m),
          Text(
            'Kode pairing berumur 15 menit. Buat kode baru, lalu bagikan '
            'lagi ke pasanganmu.',
            style: DuodleTheme.mono.copyWith(
              fontSize: 14,
              color: DuodleTheme.ink,
            ),
          ),
          const SizedBox(height: DuodleTheme.l),
          DoodleButton(
            label: 'Buat kode baru',
            expanded: true,
            loading: _creating,
            onPressed: _creating ? null : _create,
          ),
          const SizedBox(height: DuodleTheme.m),
          DoodleButton(
            label: 'Batalkan',
            variant: DoodleButtonVariant.text,
            expanded: true,
            onPressed: _cancelling ? null : _cancel,
          ),
        ],
      ),
    );
  }
}

/// SC-08 Masukkan kode (P0, guard U).
///
/// One uppercase 6-character field in the system monospace face, validated on
/// submit against POST /pairing/preview. Every case of the SRS §6.2 / §7.7
/// error model gets its own copy; an expired code is answered with a manual
/// "ask the inviter for a new code" hint, never a dead button.
class EnterCodeScreen extends ConsumerStatefulWidget {
  const EnterCodeScreen({super.key});

  @override
  ConsumerState<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends ConsumerState<EnterCodeScreen> {
  final _codeController = TextEditingController();
  bool _checking = false;
  String? _error;
  bool _expired = false;
  bool _offlineNotice = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _codeController.text.replaceAll(RegExp(r'\s'), '');
    if (code.length != 6) {
      setState(() {
        _error = 'Kode pairing harus 6 karakter.';
        _expired = false;
        _offlineNotice = false;
      });
      return;
    }
    if (ref.read(sessionProvider).offline) {
      // Nothing left the device: say so plainly and keep the input.
      setState(() {
        _offlineNotice = true;
        _error = null;
        _expired = false;
      });
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
      _expired = false;
      _offlineNotice = false;
    });
    try {
      final preview = await ref.read(backendProvider).previewInvite(code);
      if (!mounted) return;
      ref.read(enteredCodeProvider.notifier).state = code;
      context.push(
        '/pairing/confirm?from=${Uri.encodeComponent(preview.inviterName)}',
      );
    } on PairingException catch (e) {
      if (mounted) {
        setState(() {
          _error = _pairingMessage(e);
          _expired = e.code == 'PAIRING_EXPIRED';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Belum bisa memeriksa kode. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        title: const Text('Masukkan kode'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24),
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/pairing'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Masukkan kode', style: DuodleTheme.h1),
              const SizedBox(height: DuodleTheme.s),
              Text(
                'Minta kode 6 karakter ke pasanganmu. Kodenya berlaku '
                '15 menit.',
                style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
              ),
              const SizedBox(height: DuodleTheme.xl),
              TextFormField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                maxLength: 6,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [
                  _UppercaseCodeFormatter(),
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Z0-9]')),
                ],
                style: DuodleTheme.mono.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
                decoration: InputDecoration(
                  labelText: 'Kode pairing',
                  hintText: '4F 2K 9Q',
                  helperText: _expired
                      ? 'Minta kode baru ke pasanganmu.'
                      : '6 karakter, huruf dan angka.',
                  helperStyle: _expired
                      ? const TextStyle(color: DuodleTheme.warning)
                      : null,
                  counter: const SizedBox.shrink(),
                ),
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_offlineNotice) ...[
                const SizedBox(height: DuodleTheme.m),
                _Notice(
                  icon: Icons.wifi_off_outlined,
                  tone: DuodleTheme.warning,
                  title: 'Tidak ada koneksi',
                  message: 'Menunggu jaringan. Kode belum dikirim.',
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: DuodleTheme.m),
                _Notice(
                  icon: Icons.error_outline,
                  tone: DuodleTheme.error,
                  title: _expired
                      ? 'Kode ini sudah kedaluwarsa'
                      : 'Kode belum bisa dipakai',
                  message: _error!,
                ),
              ],
              const SizedBox(height: DuodleTheme.xl),
              DoodleButton(
                label: 'Cek kode',
                expanded: true,
                loading: _checking,
                onPressed: _checking ? null : _submit,
              ),
              const SizedBox(height: DuodleTheme.m),
              DoodleButton(
                label: 'Batal',
                variant: DoodleButtonVariant.text,
                expanded: true,
                onPressed: () => popOrGo(context, '/pairing'),
              ),
              const SizedBox(height: DuodleTheme.xl),
              Text(
                'Kode hanya bisa dipakai sekali.',
                textAlign: TextAlign.center,
                style: DuodleTheme.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// SC-09 Konfirmasi pasangan (P0, guard U).
///
/// Shows only the inviter's display name (FR-03: minimal identity), states
/// the consequence, and commits through `acceptPairing`. Success is claimed
/// only after the backend confirms; the guard then picks the destination.
class PairingConfirmScreen extends ConsumerStatefulWidget {
  const PairingConfirmScreen({required this.inviterName, super.key});

  final String inviterName;

  @override
  ConsumerState<PairingConfirmScreen> createState() =>
      _PairingConfirmScreenState();
}

class _PairingConfirmScreenState extends ConsumerState<PairingConfirmScreen> {
  bool _accepting = false;
  String? _error;

  Future<void> _accept(String code) async {
    setState(() {
      _accepting = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).acceptPairing(code);
      if (!mounted) return;
      ref.read(enteredCodeProvider.notifier).state = null;
      // NAV-01: the guard sends the now-active couple to Beranda.
      context.go('/');
    } on PairingException catch (e) {
      if (mounted) setState(() => _error = _pairingMessage(e));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Belum bisa menerima undangan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _accepting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.inviterName.trim().isEmpty
        ? 'Pasanganmu'
        : widget.inviterName.trim();
    // The verified code lives in enteredCodeProvider; a cold start or a
    // direct URL has none, so the accept CTA is omitted rather than faked.
    final code = ref.watch(enteredCodeProvider);

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        title: const Text('Konfirmasi pasangan'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24),
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/pairing/join'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaperCard(
                variant: PaperCardVariant.note,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UNDANGAN DARI', style: DuodleTheme.sectionLabel),
                    const SizedBox(height: DuodleTheme.s),
                    Text(name, style: DuodleTheme.h2),
                    const SizedBox(height: DuodleTheme.m),
                    Text(
                      'Jika kamu menerima, ruang bersama akan dibuat untuk '
                      'kedua akun.',
                      style: DuodleTheme.body.copyWith(
                        color: DuodleTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: DuodleTheme.l),
                _Notice(
                  icon: Icons.error_outline,
                  tone: DuodleTheme.error,
                  title: 'Belum bisa menerima',
                  message: _error!,
                ),
              ],
              const SizedBox(height: DuodleTheme.xl),
              if (code == null && _error == null) ...[
                _Notice(
                  icon: Icons.info_outline,
                  tone: DuodleTheme.warning,
                  title: 'Kode belum siap',
                  message: 'Masukkan lagi kode dari pasanganmu supaya kami '
                      'bisa memeriksa undangannya.',
                ),
                const SizedBox(height: DuodleTheme.l),
                DoodleButton(
                  label: 'Masukkan kode',
                  expanded: true,
                  onPressed: () => context.go('/pairing/join'),
                ),
              ] else ...[
                DoodleButton(
                  label: 'Terima pairing',
                  expanded: true,
                  loading: _accepting,
                  onPressed: (_accepting || code == null) ? null : () => _accept(code),
                ),
                const SizedBox(height: DuodleTheme.m),
                DoodleButton(
                  label: 'Batal',
                  variant: DoodleButtonVariant.text,
                  expanded: true,
                  // SC-09: "batal SC-08".
                  onPressed: () => popOrGo(context, '/pairing/join'),
                ),
              ],
              const SizedBox(height: DuodleTheme.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline,
                      size: 14, color: DuodleTheme.inkMuted),
                  const SizedBox(width: DuodleTheme.xs),
                  Text(
                    'Kode hanya bisa dipakai sekali',
                    style: DuodleTheme.caption,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Uppercases the pairing code as it is typed (codes are A–Z/2–9).
class _UppercaseCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    if (upper == newValue.text) return newValue;
    return TextEditingValue(
      text: upper,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}

/// `4F2K9Q` → `4F 2K 9Q` for the monospace display (§4.2 code grouping).
String _spacedCode(String code) {
  final clean = code.replaceAll(RegExp(r'\s'), '');
  final parts = <String>[];
  for (var i = 0; i < clean.length; i += 2) {
    final end = i + 2 < clean.length ? i + 2 : clean.length;
    parts.add(clean.substring(i, end));
  }
  return parts.join(' ');
}

/// `HH.mm` — Indonesian clock label without an intl locale dependency.
String _clockLabel(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}'
    '.${time.minute.toString().padLeft(2, '0')}';

/// SRS §6.2 / §7.7 error model → distinct, non-judgmental copy. Expired and
/// reused codes always point at a new code from the inviter, because only
/// the inviter can create one.
String _pairingMessage(PairingException e) => switch (e.code) {
      'INVALID_CODE' => 'Kode tidak dikenali. Periksa kembali ejaan kodenya.',
      'PAIRING_EXPIRED' => 'Kode pairing berumur 15 menit. Minta pasangan '
          'membuat kode baru, lalu coba lagi.',
      'USED_OR_REVOKED' => 'Kode ini sudah dipakai atau dibatalkan. Minta '
          'kode baru.',
      'REVOKED' => 'Undangan ini sudah dibatalkan. Minta kode baru.',
      'ALREADY_PAIRED' => 'Kalian sudah berada di ruang bersama.',
      'CREATOR_PAIRED' => 'Pengundang sudah terhubung dengan orang lain.',
      'SELF_PAIR' => 'Kamu tidak bisa memasangkan kode buatanmu sendiri.',
      'RATE_LIMITED' =>
        'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
      _ => 'Kode belum bisa dipakai. Coba lagi sebentar ya.',
    };

/// Inline failure line: icon + monospace text (never color alone, DG-06).
class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 20, color: DuodleTheme.error),
        const SizedBox(width: DuodleTheme.s),
        Expanded(
          child: Text(
            message,
            style: DuodleTheme.mono.copyWith(color: DuodleTheme.error),
          ),
        ),
      ],
    );
  }
}

/// Inline notice card: icon + title + monospace body.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.l),
      decoration: BoxDecoration(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        border: Border.all(color: tone, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: tone),
              const SizedBox(width: DuodleTheme.s),
              Expanded(
                child: Text(
                  title,
                  style: DuodleTheme.title.copyWith(color: tone),
                ),
              ),
            ],
          ),
          const SizedBox(height: DuodleTheme.s),
          Text(
            message,
            style: DuodleTheme.mono.copyWith(
              fontSize: 14,
              color: DuodleTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// DS-03 tab segment: vanilla track pill, selected = surface fill + primary
/// border/text (mirrors the artboard's "Tabs" bar). ≥ 48 dp tap target.
class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius - 2),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: DuodleTheme.minTouchTarget,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? DuodleTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(DuodleTheme.inputRadius - 2),
            border: Border.all(
              color: selected ? DuodleTheme.primary : Colors.transparent,
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: DuodleTheme.m),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: DuodleTheme.fontBody,
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: selected ? DuodleTheme.primary : DuodleTheme.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
