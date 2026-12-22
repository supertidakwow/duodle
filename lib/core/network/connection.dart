import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/supabase_env.dart';

enum NetworkStatus {
  checking('Memeriksa koneksi…'),
  online('Online'),
  offline('Offline, tidak ada internet'),
  unreachable('Server Duodle tidak terjangkau');

  const NetworkStatus(this.label);
  final String label;
  bool get unavailable => this == offline || this == unreachable;
}

/// Probe hanya ke proyek sendiri, tanpa token sesi atau data pengguna.
Future<bool> _health() async {
  final client = HttpClient();
  Future<bool> check() async {
    final uri = Uri.parse(SupabaseEnv.url).resolve('/auth/v1/health');
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set('apikey', SupabaseEnv.key);
    final response = await request.close();
    if (response.statusCode != 200) return false;
    final body = await response.transform(utf8.decoder).join();
    final json = jsonDecode(body);
    return json is Map && json['version'] is String;
  }

  try {
    return await check().timeout(const Duration(seconds: 5));
  } finally {
    client.close(force: true);
  }
}

final connectionProvider =
    StateNotifierProvider<ConnectionMonitor, NetworkStatus>((ref) {
      final connectivity = Connectivity();
      final monitor = ConnectionMonitor(
        connectivity.checkConnectivity,
        _health,
      );
      if (SupabaseEnv.configured) {
        monitor.start(connectivity.onConnectivityChanged);
        final lifecycle = AppLifecycleListener(
          onResume: monitor.resume,
          onPause: monitor.pause,
          onHide: monitor.pause,
        );
        ref.onDispose(lifecycle.dispose);
      }
      return monitor;
    });

class ConnectionMonitor extends StateNotifier<NetworkStatus> {
  ConnectionMonitor(this.interfaces, this.probe)
    : super(NetworkStatus.checking);

  final Future<List<ConnectivityResult>> Function() interfaces;
  final Future<bool> Function() probe;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _timer;
  int _generation = 0;
  bool _paused = false;

  void start(Stream<List<ConnectivityResult>> changes) {
    _subscription = changes.listen(refresh, onError: (Object _) => refresh());
    resume();
  }

  void pause() {
    _paused = true;
    _generation++;
    _timer?.cancel();
  }

  void resume() {
    _paused = false;
    unawaited(refresh());
  }

  Future<void> refresh([List<ConnectivityResult>? event]) async {
    if (_paused || !mounted) return;
    _timer?.cancel();
    final generation = ++_generation;
    NetworkStatus next;
    try {
      final connections = event ?? await interfaces();
      if (generation != _generation) return;
      if (connections.isNotEmpty &&
          connections.every((c) => c == ConnectivityResult.none)) {
        next = NetworkStatus.offline;
      } else {
        next = await probe() ? NetworkStatus.online : NetworkStatus.unreachable;
      }
    } catch (_) {
      next = NetworkStatus.unreachable;
    }
    // Hasil lama dapat tiba setelah HP memutus Wi-Fi atau pindah jaringan.
    if (generation != _generation || !mounted) return;
    state = next;
    _timer = Timer(Duration(seconds: next.unavailable ? 15 : 60), refresh);
  }

  @override
  void dispose() {
    pause();
    _subscription?.cancel();
    super.dispose();
  }
}
