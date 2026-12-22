import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:kompak_flutter/kompak_flutter.dart' as kompak;
import 'package:krippgc_flutter/krippgc_flutter.dart' as krip;

/// File terenkripsi dan envelope sesuai urutan penerima.
typedef SealedFile = ({File payload, List<Uint8List> envelopes});

/// Direktori hasil hanya berisi foto dan thumbnail terenkripsi.
typedef SealedPhoto = ({
  Directory directory,
  SealedFile photo,
  SealedFile thumbnail,
  int originalBytes,
  int selectedBytes,
  String format,
  bool usedOriginal,
  String? capturedAt,
});

/// Muat kedua library sekali per isolate.
/// Tes desktop mengambil build release dari repo di sebelah Duodle.
class MediaEngines {
  MediaEngines._();
  static Future<MediaEngines>? _loading;

  static Future<MediaEngines> load() => _loading ??= _initialize();

  static ExternalLibrary _open(String repo, String name) {
    if (Platform.isAndroid) return ExternalLibrary.open('lib$name.so');
    if (!Platform.isLinux && !Platform.isWindows && !Platform.isMacOS) {
      throw UnsupportedError('Platform belum didukung.');
    }
    final file = Platform.isWindows
        ? '$name.dll'
        : 'lib$name.${Platform.isMacOS ? "dylib" : "so"}';
    final path = File(
      'packages/$repo/bindings/flutter/rust/target/release/$file',
    );
    if (!path.existsSync()) {
      throw StateError(
        'Bangun $file dari folder Duodle dengan dart run tool/build_engines.dart',
      );
    }
    return ExternalLibrary.open(path.absolute.path);
  }

  static Future<MediaEngines> _initialize() async {
    final compression = _open('kompak', 'kompak_flutter');
    final encryption = _open('krippqc', 'krippgc_flutter');
    await kompak.KompakBridge.init(externalLibrary: compression);
    await krip.KripPgcBridge.init(externalLibrary: encryption);
    return MediaEngines._();
  }

  Future<krip.IdentityBundle> createIdentity(Uint8List password) =>
      krip.createIdentity(password: password);

  Future<File> preparePhoto(Uint8List bytes, Directory work) async {
    final dir = await work.createTemp('photo-');
    final source = await File.fromUri(dir.uri.resolve('source'))
        .writeAsBytes(bytes);
    final report = await kompak.compressPhoto(
      inputPath: source.path,
      outputPath: dir.uri.resolve('photo.webp').toFilePath(),
      thumbnailPath: dir.uri.resolve('thumb.webp').toFilePath(),
    );
    return File(report.selectedPath);
  }

  Future<Uint8List> sealFile(
    File source,
    File target,
    Uint8List recipient,
  ) async {
    final envelopes = await krip.encrypt(
      inputPath: source.path,
      payloadPath: target.path,
      recipients: [recipient],
    );
    return envelopes.single;
  }

  /// Gunakan folder privat dan kunci publik yang sudah diverifikasi.
  /// Simpan envelope sebelum melepas hasil ini.
  Future<SealedPhoto> sealPhoto({
    required File source,
    required Directory privateRoot,
    required List<Uint8List> verifiedRecipients,
  }) async {
    if (verifiedRecipients.isEmpty) {
      throw ArgumentError('Pilih minimal satu penerima.');
    }
    final keys = verifiedRecipients.map(Uint8List.fromList).toList();
    final work = await privateRoot.createTemp('prepare-');
    try {
      final preview = work.uri.resolve('thumb.webp').toFilePath();
      final report = await kompak.compressPhoto(
        inputPath: source.absolute.path,
        outputPath: work.uri.resolve('main.webp').toFilePath(),
        thumbnailPath: preview,
      );
      final sealed = await privateRoot.createTemp('sealed-');
      Future<SealedFile> encrypt(String input, String name) async {
        final payload = File.fromUri(sealed.uri.resolve('$name.kpgf'));
        final envelopes = await krip.encrypt(
          inputPath: input,
          payloadPath: payload.path,
          recipients: keys,
        );
        return (payload: payload, envelopes: envelopes);
      }

      try {
        // selectedPath can point to the original. Delete only our own work directory.
        final photo = await encrypt(report.selectedPath, 'photo');
        final thumbnail = await encrypt(preview, 'thumb');
        return (
          directory: sealed,
          photo: photo,
          thumbnail: thumbnail,
          originalBytes: report.originalBytes,
          selectedBytes: report.outputBytes,
          format: report.format,
          usedOriginal: report.usedOriginal,
          capturedAt: report.capturedAt,
        );
      } catch (_) {
        await sealed.delete(recursive: true);
        rethrow;
      }
    } finally {
      await work.delete(recursive: true);
    }
  }

  /// Hasil baru disimpan setelah seluruh file lolos autentikasi.
  Future<void> open({
    required File payload,
    required Uint8List envelope,
    required Uint8List encryptedIdentity,
    required Uint8List password,
    required File destination,
  }) => krip.decrypt(
    payloadPath: payload.path,
    outputPath: destination.path,
    envelope: envelope,
    encryptedIdentity: encryptedIdentity,
    password: password,
  );
}
