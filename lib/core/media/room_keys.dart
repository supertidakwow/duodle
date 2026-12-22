import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:krippgc_flutter/krippgc_flutter.dart' as krip;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/errors.dart';
import 'media_engines.dart';
import 'memory_vault.dart';

/// Hanya KPGP dan KPGR yang boleh meninggalkan perangkat.
class RoomKeys {
  RoomKeys(this.client, this.user, this.room);
  final SupabaseClient client;
  final String user, room;
  static const _storage = FlutterSecureStorage();
  MemoryVault get vault => MemoryVault(
    user,
    room,
    lookupPublicKey: () async {
      try {
        return await publicKey(user).timeout(const Duration(seconds: 8));
      } on PostgrestException {
        throw ValidationException(
          'KEY_DIRECTORY',
          'Tidak bisa membaca kunci akun. Periksa izin dan konfigurasi Supabase.',
        );
      } on Exception {
        throw ValidationException(
          'KEY_OFFLINE',
          'Penyimpanan pertama memerlukan koneksi untuk memeriksa kunci akun. Hubungkan internet dan coba lagi.',
        );
      }
    },
  );

  void _checkSession() {
    if (client.auth.currentUser?.id != user) throw StateError('Sesi berubah.');
  }

  Future<Uint8List?> _get(String table, String column, String owner) async {
    _checkSession();
    final row = await client
        .from(table)
        .select(column)
        .eq('couple_id', room)
        .eq('user_id', owner)
        .maybeSingle();
    _checkSession();
    return row == null ? null : base64Decode(row[column] as String);
  }

  Future<Uint8List?> publicKey(String owner) =>
      _get('room_public_keys', 'public_key', owner);
  Future<Uint8List?> backup() =>
      _get('room_identity_backups', 'encrypted_backup', user);

  Future<void> publish() async {
    _checkSession();
    final key = await vault.ensurePublicKey();
    _checkSession();
    await client.from('room_public_keys').insert({
      'couple_id': room,
      'user_id': user,
      'public_key': base64Encode(key),
    });
  }

  Future<void> saveBackup(Uint8List encrypted) async {
    _checkSession();
    await client.from('room_identity_backups').insert({
      'couple_id': room,
      'user_id': user,
      'encrypted_backup': base64Encode(encrypted),
    });
  }

  Future<void> restore(String code) async {
    final encrypted = await backup();
    final own = await publicKey(user);
    if (encrypted == null || own == null) {
      throw StateError('Cadangan tidak ditemukan.');
    }
    final secret = base64Url.decode(code.trim());
    try {
      await vault.restoreRecovery(encrypted, secret, own);
    } finally {
      secret.fillRange(0, secret.length, 0);
    }
  }

  static Future<String> fingerprint(Uint8List key) async {
    await MediaEngines.load();
    final bytes = await krip.fingerprint(publicKey: key);
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  String _pin(String partner) => 'duodle.pin.$user.$room.$partner';
  Future<String?> pinned(String partner) => _storage.read(key: _pin(partner));

  Future<void> confirm(String partner, String displayed) async {
    final key = await publicKey(partner);
    if (key == null || await fingerprint(key) != displayed) {
      throw StateError('Kunci berubah. Periksa kembali dengan pasangan.');
    }
    await _storage.write(key: _pin(partner), value: displayed);
  }

  Future<Uint8List> verifiedRecipient(String partner) async {
    final key = await publicKey(partner);
    if (key == null || await pinned(partner) != await fingerprint(key)) {
      throw StateError('Verifikasi kunci pasangan diperlukan.');
    }
    return key;
  }
}
