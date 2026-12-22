import 'dart:async';

/// Satu pekerja per sesi. Daftar pekerjaan berasal dari disk, termasuk saat restart.
class UploadQueue<T> {
  UploadQueue({
    required this.pending,
    required this.send,
    required this.complete,
    required this.notify,
  });
  final Future<List<T>> Function() pending;
  final Future<void> Function(T) send;
  final Future<void> Function(T) complete;
  final void Function(String message) notify;

  bool _online = false, _disposed = false, _again = false;
  int _attempt = 0;
  Future<void>? _running;
  Timer? _retry;
  bool get active => _online && !_disposed;

  void setOnline(bool online) {
    if (_online == online || _disposed) return;
    _online = online;
    _retry?.cancel();
    if (online) unawaited(drain());
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
  }

  Future<void> drain() {
    if (!active) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    _retry?.cancel();
    return _running = _process().whenComplete(() {
      _running = null;
      if (_again && active) unawaited(drain());
    });
  }

  Future<void> _process() async {
    _again = false;
    var sent = 0;
    String? problem;
    try {
      for (final job in await pending()) {
        if (!active) return;
        try {
          await send(job);
          if (_disposed) return;
          await complete(job);
          sent++;
        } on UploadBlocked catch (e) {
          problem = e.message;
        } catch (_) {
          problem = 'Unggahan tertunda. Akan dicoba lagi.';
        }
      }
    } catch (_) {
      problem = 'Antrean belum bisa dibaca.';
    }
    if (!active) return;
    if (problem == null) {
      _attempt = 0;
      if (sent > 0) notify('Unggahan selesai.');
      return;
    }
    if (_attempt == 0) notify(problem);
    const delays = [5, 15, 30, 60, 120, 300];
    _retry = Timer(Duration(seconds: delays[_attempt]), drain);
    if (_attempt < delays.length - 1) _attempt++;
  }
}

class UploadBlocked implements Exception {
  const UploadBlocked(this.message);
  final String message;
}
