import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:krippgc_flutter/krippgc_flutter.dart' as krip;
import 'package:path_provider/path_provider.dart';
import 'package:synchronized/synchronized.dart';

import '../data/errors.dart';
import '../data/models.dart';
import 'media_engines.dart';

typedef UploadJob = ({String id, String digest});
typedef UploadPayload = ({
  Uint8List ciphertext,
  Uint8List owner,
  Uint8List partner,
});

/// Satu berkas per kenangan. Panjang envelope (u32 BE), KPGE, lalu KPGF.
/// Isi KPGF adalah satu baris JSON diikuti byte foto sesuai urutan panjangnya.
class MemoryVault {
  MemoryVault(this.user, this.room, {this.root, this.lookupPublicKey});

  final String user;
  final String room;
  final Directory? root;
  final Future<Uint8List?> Function()? lookupPublicKey;
  static const _keys = FlutterSecureStorage();
  String get _key => 'duodle.v1.$user.$room';
  bool readFailed = false;

  Future<Directory> _folder() async {
    final base = root ?? await getApplicationSupportDirectory();
    final folder = Directory.fromUri(base.uri.resolve(_key));
    return folder.create(recursive: true);
  }

  Future<T> _withIdentity<T>(
    Directory folder,
    Future<T> Function(MediaEngines, Uint8List, Uint8List, Uint8List) use,
  ) async {
    final api = await MediaEngines.load();
    final stored = await _keys.read(key: _key);
    final random = Random.secure();
    final password = Uint8List(32);
    try {
      if (stored == null) {
        if (await folder.list().any((e) => e.path.endsWith('.memory'))) {
          throw StateError('Kunci lokal tidak tersedia.');
        }
        if (await lookupPublicKey?.call() != null) {
          throw ValidationException(
            'RESTORE_REQUIRED',
            'Pulihkan kunci di Pengaturan → Kunci dan pemulihan sebelum menyimpan.',
          );
        }
        for (var i = 0; i < password.length; i++) {
          password[i] = random.nextInt(256);
        }
        final id = await api.createIdentity(password);
        await _store(id, password);
        return await use(api, password, id.encryptedIdentity, id.publicKey);
      }
      final values = (jsonDecode(stored) as List).cast<String>();
      password.setAll(0, base64Decode(values[0]));
      return await use(
        api,
        password,
        base64Decode(values[1]),
        base64Decode(values[2]),
      );
    } finally {
      password.fillRange(0, password.length, 0);
    }
  }

  Future<void> _store(krip.IdentityBundle id, Uint8List password) =>
      _keys.write(
        key: _key,
        value: jsonEncode([
          base64Encode(password),
          base64Encode(id.encryptedIdentity),
          base64Encode(id.publicKey),
        ]),
      );

  Future<Uint8List?> localPublicKey() async {
    final stored = await _keys.read(key: _key);
    if (stored == null) return null;
    return base64Decode((jsonDecode(stored) as List)[2]);
  }

  Future<Uint8List> ensurePublicKey() => _lock.synchronized(
    () async => _withIdentity(
      await _folder(),
      (api, password, identity, key) async => key,
    ),
  );

  Future<krip.RecoveryBundle> exportRecovery() => _lock.synchronized(
    () async => _withIdentity(
      await _folder(),
      (api, password, identity, key) =>
          krip.exportRecovery(encryptedIdentity: identity, password: password),
    ),
  );

  Future<void> restoreRecovery(
    Uint8List encrypted,
    Uint8List secret,
    Uint8List expected,
  ) => _lock.synchronized(() async {
    await MediaEngines.load();
    final current = await localPublicKey();
    if (current != null) throw StateError('Identitas lokal sudah ada.');
    final rng = Random.secure();
    final password = Uint8List.fromList(
      List.generate(32, (_) => rng.nextInt(256)),
    );
    try {
      final id = await krip.restoreRecovery(
        encryptedBackup: encrypted,
        recoveryKey: secret,
        newPassword: password,
      );
      if (base64Encode(id.publicKey) != base64Encode(expected)) {
        throw StateError('Kunci cadangan tidak cocok dengan akun ini.');
      }
      await _store(id, password);
    } finally {
      password.fillRange(0, password.length, 0);
    }
  });

  // Semua berkas sementara ada di cache privat, termasuk sumber Kompak.
  Future<T> _temporary<T>(Future<T> Function(Directory) action) async {
    final dir = await Directory.systemTemp.createTemp('duodle-memory-');
    try {
      return await action(dir);
    } finally {
      await dir.delete(recursive: true);
    }
  }

  File _record(Directory folder, String id) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw const FormatException('ID tidak valid');
    }
    return File.fromUri(folder.uri.resolve('$id.memory'));
  }

  static final _lock = Lock();

  Future<void> write(Memory m, {bool share = false}) =>
      _lock.synchronized(() => _write(m, share));

  Future<void> _write(Memory m, bool share) async {
    if (m.authorId != user || m.coupleId != room || m.photos.length > 10) {
      throw StateError('Kenangan tidak sesuai ruang.');
    }
    final folder = await _folder();
    final target = _record(folder, m.id);
    await _withIdentity(folder, (api, password, identity, publicKey) async {
      await _temporary((dir) async {
        final photos = <File>[];
        for (final bytes in m.photos) {
          photos.add(await api.preparePhoto(bytes, dir));
        }
        final plain = File.fromUri(dir.uri.resolve('journal'));
        final sink = plain.openWrite();
        try {
          sink.writeln(
            jsonEncode({
              'v': 1,
              'id': m.id,
              'room': room,
              'author': user,
              'name': m.authorName,
              'date': m.memoryDate.toIso8601String(),
              'title': m.title,
              'caption': m.caption,
              'tags': m.tags,
              'version': m.version,
              'sizes': [for (final photo in photos) await photo.length()],
            }),
          );
          for (final photo in photos) {
            await sink.addStream(photo.openRead());
          }
        } finally {
          await sink.close();
        }
        final payload = File.fromUri(dir.uri.resolve('journal.kpgf'));
        final envelope = await api.sealFile(plain, payload, publicKey);
        // Rename hanya setelah seluruh ciphertext selesai ditulis.
        final stage = await folder.createTemp('pending-');
        try {
          final output = File.fromUri(stage.uri.resolve('record'));
          final out = output.openWrite();
          try {
            out.add(
              (ByteData(4)..setUint32(0, envelope.length)).buffer.asUint8List(),
            );
            out.add(envelope);
            await out.addStream(payload.openRead());
          } finally {
            await out.close();
          }
          // Penanda dibuat sebelum rename. Setelah crash hanya versi yang cocok dikirim.
          if (share) {
            if (await payload.length() > 50000000) {
              throw ValidationException(
                'UPLOAD_SIZE',
                'Kenangan melebihi 50 MB. Kurangi foto atau simpan di HP saja.',
              );
            }
            await _marker(folder, (
              id: m.id,
              digest: sha256.convert(envelope).toString(),
            )).create();
          }
          await output.rename(target.path);
        } finally {
          await stage.delete(recursive: true);
        }
      });
    });
  }

  File _marker(Directory dir, UploadJob job) =>
      File.fromUri(dir.uri.resolve('${job.id}.${job.digest}.upload'));

  Future<Uint8List> _owner(File file) async {
    final input = await file.open();
    try {
      final header = await input.read(4);
      if (header.length != 4) throw const FormatException();
      final size = ByteData.sublistView(header).getUint32(0);
      if (size == 0 || size > 65536 || size + 4 > await file.length()) {
        throw const FormatException();
      }
      final bytes = await input.read(size);
      if (bytes.length != size) throw const FormatException();
      return bytes;
    } finally {
      await input.close();
    }
  }

  Future<bool> _current(Directory folder, UploadJob job) async {
    final file = _record(folder, job.id);
    return await file.exists() &&
        sha256.convert(await _owner(file)).toString() == job.digest;
  }

  Future<bool> current(UploadJob job) =>
      _lock.synchronized(() async => _current(await _folder(), job));

  Future<List<UploadJob>> pending() => _lock.synchronized(() async {
    final folder = await _folder();
    final result = <UploadJob>[];
    final pattern = RegExp(r'^([a-zA-Z0-9_-]+)\.([a-f0-9]{64})\.upload$');
    await for (final entry in folder.list(followLinks: false)) {
      if (entry is! File) continue;
      final match = pattern.firstMatch(entry.uri.pathSegments.last);
      if (match == null) continue;
      final job = (id: match[1]!, digest: match[2]!);
      try {
        if (!await _current(folder, job)) {
          await entry.delete();
          continue;
        }
      } on FormatException {
        // Biarkan pekerja melaporkan file rusak tanpa menghalangi file lain.
      }
      result.add(job);
    }
    return result..sort((a, b) => a.id.compareTo(b.id));
  });

  Future<void> complete(UploadJob job) => _lock.synchronized(() async {
    final file = _marker(await _folder(), job);
    if (await file.exists()) await file.delete();
  });

  Future<UploadPayload> prepareUpload(
    UploadJob job,
    Uint8List recipient,
  ) async {
    final folder = await _folder();
    return _temporary((dir) async {
      final payload = File.fromUri(dir.uri.resolve('upload.kpgf'));
      final owner = await _lock.synchronized(() async {
        final file = _record(folder, job.id);
        if (!await _current(folder, job)) throw StateError('Versi berubah.');
        final envelope = await _owner(file);
        await file.openRead(4 + envelope.length).pipe(payload.openWrite());
        return envelope;
      });
      return _withIdentity(folder, (api, password, identity, publicKey) async {
        final partner = await krip.rewrap(
          payloadPath: payload.path,
          envelope: owner,
          encryptedIdentity: identity,
          password: password,
          recipient: recipient,
        );
        return (
          ciphertext: await payload.readAsBytes(),
          owner: owner,
          partner: partner,
        );
      });
    });
  }

  Future<List<Memory>> readAll() => _lock.synchronized(_readAll);

  Future<List<Memory>> _readAll() async {
    final result = <Memory>[];
    readFailed = false;
    try {
      final folder = await _folder();
      final files = await folder
          .list(followLinks: false)
          .where((e) => e is File && e.path.endsWith('.memory'))
          .cast<File>()
          .toList();
      if (files.isEmpty) return result;
      await _withIdentity(folder, (api, password, identity, publicKey) async {
        for (final file in files) {
          try {
            result.add(
              await _temporary((dir) async {
                final envelope = await _owner(file);
                final payload = File.fromUri(dir.uri.resolve('journal.kpgf'));
                await file
                    .openRead(4 + envelope.length)
                    .pipe(payload.openWrite());
                final plain = File.fromUri(dir.uri.resolve('journal'));
                await api.open(
                  payload: payload,
                  envelope: envelope,
                  encryptedIdentity: identity,
                  password: password,
                  destination: plain,
                );
                final bytes = await plain.readAsBytes();
                final end = bytes.indexOf(10);
                final meta = jsonDecode(
                  utf8.decode(bytes.sublist(0, end)),
                ) as Map<String, dynamic>;
                if (meta['v'] != 1 ||
                    meta['author'] != user ||
                    meta['room'] != room ||
                    _record(folder, meta['id']).path != file.path) {
                  throw const FormatException();
                }
                var pos = end + 1;
                final photos = <Uint8List>[];
                for (final size in (meta['sizes'] as List).cast<int>()) {
                  photos.add(Uint8List.sublistView(bytes, pos, pos + size));
                  pos += size;
                }
                if (pos != bytes.length) throw const FormatException();
                return Memory(
                  id: meta['id'],
                  authorId: user,
                  coupleId: room,
                  authorName: meta['name'],
                  memoryDate: DateTime.parse(meta['date']),
                  title: meta['title'],
                  caption: meta['caption'],
                  tags: (meta['tags'] as List).cast<String>(),
                  version: meta['version'],
                  photos: photos,
                );
              }),
            );
          } catch (_) {
            // Satu file rusak tidak boleh menyembunyikan kenangan lainnya.
            readFailed = true;
          }
        }
      });
    } catch (_) {
      readFailed = true;
    }
    return result;
  }

  Future<void> remove(String id) => _lock.synchronized(() async {
    await _record(await _folder(), id).delete();
  });
}
