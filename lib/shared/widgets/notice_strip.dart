import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/network/connection.dart';
import '../../core/media/b2_upload.dart';

/// Pesan singkat di atas navigator, tanpa menggeser isi halaman.
class NoticeStrip extends ConsumerStatefulWidget {
  const NoticeStrip({super.key, required this.child});
  final Widget child;

  static void show(BuildContext context, String message) {
    context.findAncestorStateOfType<_NoticeStripState>()?._show(message);
  }

  @override
  ConsumerState<NoticeStrip> createState() => _NoticeStripState();
}

class _NoticeStripState extends ConsumerState<NoticeStrip> {
  Timer? _timer;
  String? _message;

  @override
  void initState() {
    super.initState();
    ref.listenManual(uploadNoticeProvider, (_, message) {
      if(message!=null) _show(message);
    });
    ref.listenManual(connectionProvider, (previous, next) {
      if (next == previous || next == NetworkStatus.checking) return;
      if (next == NetworkStatus.online && previous?.unavailable != true) return;
      _show(next == NetworkStatus.online ? 'Koneksi kembali' : next.label);
    }, fireImmediately: true);
  }

  void _show(String message) {
    _timer?.cancel();
    setState(() => _message = message);
    _timer = Timer(const Duration(seconds: 3), () {
      setState(() => _message = null);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      Positioned(
        top: MediaQuery.paddingOf(context).top,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.topCenter,
            child: _message == null
                ? const SizedBox.shrink()
                : Semantics(
                    liveRegion: true,
                    child: ColoredBox(
                      color: DuodleTheme.inverseSurface,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 3,
                          horizontal: 8,
                        ),
                        child: Text(
                          _message!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            inherit: false,
                            color: DuodleTheme.onInverseSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ],
  );
}
