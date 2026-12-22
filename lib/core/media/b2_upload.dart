import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_env.dart';
import '../network/connection.dart';
import '../session/session_controller.dart';
import 'memory_vault.dart';
import 'room_keys.dart';
import 'upload_queue.dart';

final uploadNoticeProvider = StateProvider<String?>((ref) => null);

final uploadQueueProvider = Provider<UploadQueue<UploadJob>?>((ref) {
  if (!SupabaseEnv.configured) return null;
  final (user, room, partner) = ref.watch(
    sessionProvider.select(
      (s) =>
          (s.user?.id, s.isPaired ? s.couple?.id : null, s.couple?.partnerId),
    ),
  );
  if (user == null || room == null || partner == null) return null;
  final keys = RoomKeys(Supabase.instance.client, user, room);
  final vault = keys.vault;
  late final UploadQueue<UploadJob> queue;
  final uploader = B2Upload(keys, partner, () => queue.active);
  queue = UploadQueue<UploadJob>(
    pending: vault.pending,
    send: uploader.send,
    complete: vault.complete,
    notify: (message) =>
        ref.read(uploadNoticeProvider.notifier).state = message,
  );
  ref.onDispose(queue.dispose);
  ref.listen(
    connectionProvider,
    (_, status) => queue.setOnline(status == NetworkStatus.online),
    fireImmediately: true,
  );
  return queue;
});

/// Identitas reservasi stabil untuk satu versi ciphertext, termasuk setelah restart.
String mediaUuid(String digest) {
  final hex = digest.substring(0, 32);
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-8${hex.substring(13, 16)}-a${hex.substring(17, 20)}-${hex.substring(20)}';
}

class B2Upload {
  B2Upload(this.keys, this.partner, this.active);
  final RoomKeys keys;
  final String partner;
  final bool Function() active;

  Future<void> send(UploadJob job) async {
    final client = keys.client;
    final vault = keys.vault;
    final id = mediaUuid(job.digest);
    Future<void> guard() async {
      if (!await vault.current(job) ||
          !active() ||
          client.auth.currentUser?.id != keys.user) {
        throw StateError('Sesi atau versi berubah.');
      }
    }

    Future<Map> rpc(
      String name, [
      Map<String, dynamic> extra = const {},
    ]) async {
      await guard();
      final result =
          await client
                  .rpc(name, params: {'p_media_id': id, ...extra})
                  .timeout(const Duration(seconds: 20))
              as Map;
      if (result['ok'] != true) {
        throw UploadBlocked(switch (result['error']) {
          'STORAGE_QUOTA_EXCEEDED' =>
            'Penyimpanan penuh. Unggahan tetap di antrean.',
          'ROOM_UNAVAILABLE' => 'Ruang belum tersedia untuk unggahan.',
          _ => 'Unggahan tertunda. Periksa akses ruang dan kunci.',
        });
      }
      return result;
    }

    await guard();
    late final UploadPayload payload;
    try {
      final local = await vault.localPublicKey();
      final registered = await keys
          .publicKey(keys.user)
          .timeout(const Duration(seconds: 15));
      if (local == null ||
          registered == null ||
          base64Encode(local) != base64Encode(registered)) {
        throw const UploadBlocked(
          'Periksa kunci publikmu di Pengaturan sebelum mengunggah.',
        );
      }
      final recipient = await keys
          .verifiedRecipient(partner)
          .timeout(const Duration(seconds: 15));
      payload = await vault.prepareUpload(job, recipient);
    } on StateError {
      throw const UploadBlocked(
        'Verifikasi kunci pasangan untuk melanjutkan unggahan.',
      );
    }
    final reservation = await rpc('reserve_media', {
      'p_visibility': 'shared',
      'p_purpose': 'memory',
      'p_couple_id': keys.room,
      'p_byte_size': payload.ciphertext.length,
      'p_encryption_metadata': {
        'format': 'KPGF1',
        'sha256': sha256.convert(payload.ciphertext).toString(),
      },
    });
    if (reservation['media_id'] != id ||
        reservation['bucket_id'] != 'duodle-media') {
      throw StateError('Reservasi B2 tidak cocok.');
    }
    if (reservation['status'] == 'ready') return;
    await rpc('attach_memory_envelopes', {
      'p_owner_envelope': base64Encode(payload.owner),
      'p_partner_envelope': base64Encode(payload.partner),
      'p_partner': partner,
    });
    await guard();
    final response = await client.functions
        .invoke(
          'b2-upload',
          queryParameters: {'media_id': id},
          headers: {'Content-Type': 'application/octet-stream'},
          body: payload.ciphertext,
        )
        .timeout(const Duration(minutes: 3));
    if (response.data is! Map ||
        response.data['ok'] != true ||
        response.data['media_id'] != id) {
      throw StateError('Belum ada bukti unggah.');
    }
    final ready = await rpc('finalize_media');
    if (ready['status'] != 'ready' || ready['media_id'] != id) {
      throw StateError('Belum siap.');
    }
  }
}
