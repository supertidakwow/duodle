import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/network/connection.dart';
import '../../core/media/room_keys.dart';
import '../../core/media/b2_upload.dart';

class RoomKeysScreen extends ConsumerStatefulWidget {
  const RoomKeysScreen(this.keys, this.partner, {super.key});
  final RoomKeys keys;
  final String partner;
  @override
  ConsumerState<RoomKeysScreen> createState() => _RoomKeysState();
}

class _RoomKeysState extends ConsumerState<RoomKeysScreen> {
  RoomKeys get keys => widget.keys;
  String? own, other, pin, error;
  bool busy = false,
      loaded = false,
      registered = false,
      hasBackup = false,
      needsRestore = false;
  final code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _run([Future<void> Function()? action]) async {
    if (busy || ref.read(connectionProvider) == NetworkStatus.offline) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action?.call();
      if (!mounted) return;
      final server = await keys.publicKey(keys.user);
      final local = await keys.vault.localPublicKey();
      if (server != null &&
          local != null &&
          base64Encode(server) != base64Encode(local)) {
        throw StateError(
          'Identitas lokal berbeda dari server. Kunci lokal dipertahankan. Gunakan HP asal untuk memeriksa akun.',
        );
      }
      final partner = await keys.publicKey(widget.partner);
      registered = server != null;
      needsRestore = registered && local == null;
      own = local == null ? null : await RoomKeys.fingerprint(local);
      other = partner == null ? null : await RoomKeys.fingerprint(partner);
      pin = await keys.pinned(widget.partner);
      hasBackup = await keys.backup() != null;
      loaded = true;
    } on PostgrestException {
      error = 'Data kunci tidak dapat diakses. Periksa sesi, izin dan migrasi Supabase.';
      loaded = false;
    } on StateError catch (e) {
      error = e.message;
      loaded = false;
    } catch (_) {
      error = needsRestore
          ? 'Gagal memulihkan. Periksa kode dan koneksi.'
          : 'Kunci belum bisa dibuka. Periksa koneksi dan library Rust.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> _backup() async {
    final bundle = await keys.vault.exportRecovery();
    try {
      if (!mounted) return;
      final secret = base64Url.encode(bundle.recoveryKey);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Simpan kode pemulihan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Simpan di pengelola kata sandi terpisah dari HP ini. Kode hanya tampil sekarang. Jangan bagikan kepada siapa pun.',
                ),
                const SizedBox(height: 16),
                SelectableText(secret),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sudah disimpan'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) await keys.saveBackup(bundle.encryptedBackup);
    } finally {
      bundle.recoveryKey.fillRange(0, bundle.recoveryKey.length, 0);
    }
  }

  Widget _printKey(String value) => SelectableText(
    RegExp('.{4}').allMatches(value).map((m) => m[0]).join(' '),
    style: const TextStyle(fontFamily: 'monospace', height: 1.5),
  );

  @override
  Widget build(BuildContext context) {
    final network = ref.watch(connectionProvider);
    ref.listen(connectionProvider, (previous, next) {
      if (previous?.unavailable == true &&
          next == NetworkStatus.online &&
          !busy) {
        _run();
      }
    });
    return Scaffold(
      appBar: AppBar(title: const Text('Kunci dan pemulihan')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (loaded && !busy && network != NetworkStatus.offline) ...[
            Text(
              'Sidik kunci saya',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (own != null) _printKey(own!),
            if (!registered) ...[
              const Text(
                'Bagikan kunci publik ke ruang aktif agar pasangan bisa memeriksa identitasmu. Foto tetap di HP ini.',
              ),
              FilledButton(
                onPressed: () => _run(keys.publish),
                child: const Text('Bagikan kunci publik'),
              ),
            ],
            if (needsRestore && !hasBackup)
              const Text(
                'Belum ada cadangan. Buat cadangan dari HP asal dahulu.',
              ),
            if (registered && !needsRestore && !hasBackup)
              FilledButton(
                onPressed: () => _run(_backup),
                child: const Text('Cadangkan identitas'),
              ),
            if (hasBackup && !needsRestore)
              const Text(
                'Cadangan identitas terenkripsi tersedia. Simpan kode pemulihan dengan aman.',
              ),
            if (needsRestore && hasBackup) ...[
              TextField(
                controller: code,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Kode pemulihan'),
              ),
              FilledButton(
                onPressed: () => _run(() async {
                  final input = code.text;
                  code.clear();
                  await keys.restore(input);
                  if (context.mounted) Navigator.pop(context, true);
                }),
                child: const Text('Pulihkan identitas'),
              ),
            ],
            const Text(
              'Cadangan ini hanya memulihkan kunci. File kenangan belum disinkronkan antar-HP.',
            ),
            const Divider(height: 36),
            Text(
              'Sidik kunci pasangan',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (other == null)
              const Text('Pasangan belum membagikan kunci publik.'),
            if (other != null) ...[
              _printKey(other!),
              if (pin == other)
                const Text('Terverifikasi di HP ini.')
              else ...[
                if (pin != null)
                  const Text(
                    'Peringatan! Kunci pasangan berubah. Hentikan berbagi sampai identitas dikonfirmasi ulang.',
                  ),
                const Text(
                  'Cocokkan semua grup dengan “Sidik kunci saya” di HP pasangan secara langsung atau lewat telepon.',
                ),
                if (!needsRestore && registered)
                  OutlinedButton(
                    onPressed: () => _run(() async {
                      await keys.confirm(widget.partner, other!);
                      if (mounted) {
                        unawaited(ref.read(uploadQueueProvider)?.drain());
                      }
                    }),
                    child: const Text('Semua grup cocok'),
                  ),
              ],
            ],
          ],
          TextButton(
            onPressed: busy
                ? null
                : () async {
                    if (network == NetworkStatus.offline) {
                      await ref.read(connectionProvider.notifier).refresh();
                      return;
                    }
                    await _run();
                  },
            child: Text(
              network == NetworkStatus.offline
                  ? 'Hubungkan internet dan coba lagi'
                  : 'Muat ulang',
            ),
          ),
        ],
      ),
    );
  }
}
