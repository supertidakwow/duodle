import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:kompak_flutter/kompak_flutter.dart' show KompakError;
import 'package:krippgc_flutter/krippgc_flutter.dart' show BridgeError;
import 'package:material_ui/material_ui.dart';

import 'app/theme/app_theme.dart';
import 'core/media/media_engines.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    home: const EngineDemo(),
  ),
);

/// Simulasi lokal. Identitas demo tidak terhubung dengan akun Duodle.
class EngineDemo extends StatefulWidget {
  const EngineDemo({super.key});

  @override
  State<EngineDemo> createState() => _EngineDemoState();
}

class _EngineDemoState extends State<EngineDemo> {
  bool busy = false;
  String message = 'Pilih foto JPEG, PNG, atau WebP.';
  Uint8List? preview;

  Future<void> _tryPhoto() async {
    setState(() {
      busy = true;
      preview = null;
      message = 'Memuat kedua library…';
    });
    try {
      final engines = await MediaEngines.load();
      if (!mounted) return;
      final source = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (source == null) {
        message = 'Pemilihan foto dibatalkan.';
        return;
      }
      if (!mounted) return;
      setState(() => message = 'Menyiapkan foto dan mengenkripsi untuk Bob…');
      await _roundTrip(engines, File(source.path));
    } on KompakError catch (e) {
      message = 'Kompak gagal (${e.name}). Coba foto statis yang lebih kecil.';
    } on BridgeError catch (e) {
      message = 'KripPGC gagal (${e.name}). Tidak ada hasil yang ditampilkan.';
    } on FileSystemException {
      message = 'Periksa izin file dan ruang penyimpanan.';
    } catch (_) {
      message = 'Demo gagal. Periksa akses galeri dan build library native.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _roundTrip(MediaEngines engines, File source) async {
    final random = Random.secure();
    final password = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    final dir = await Directory.systemTemp.createTemp('duodle-demo-');
    try {
      final bob = await engines.createIdentity(password);
      final result = await engines.sealPhoto(
        source: source,
        privateRoot: dir,
        verifiedRecipients: [bob.publicKey],
      );
      final opened = File.fromUri(dir.uri.resolve('preview.webp'));
      await engines.open(
        payload: result.thumbnail.payload,
        envelope: result.thumbnail.envelopes.single,
        encryptedIdentity: bob.encryptedIdentity,
        password: password,
        destination: opened,
      );
      final photo = File.fromUri(dir.uri.resolve('photo'));
      await engines.open(
        payload: result.photo.payload,
        envelope: result.photo.envelopes.single,
        encryptedIdentity: bob.encryptedIdentity,
        password: password,
        destination: photo,
      );
      final size = await result.photo.payload.length();
      preview = await opened.readAsBytes();
      message =
          'Kompak · ${result.originalBytes} → ${result.selectedBytes} byte (${result.format})\n'
          'KripPGC · foto terenkripsi $size byte\n'
          'Bob berhasil membuka foto dan thumbnail.';
    } finally {
      password.fillRange(0, password.length, 0);
      await dir.delete(recursive: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Duodle · Demo lokal')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Dari Alice untuk Bob',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Alice memilih foto. Kompak menyiapkan foto dan thumbnail. KripPGC mengenkripsi keduanya untuk Bob.',
                ),
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: SizedBox(
                      height: 220,
                      child: preview == null
                          ? Center(
                              child: busy
                                  ? const CircularProgressIndicator()
                                  : const Icon(Icons.photo_outlined, size: 60),
                            )
                          : Image.memory(preview!, fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: busy ? null : _tryPhoto,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Pilih foto dari galeri'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Semua proses berlangsung di perangkat ini. Tidak ada unggahan. File hasil demo dihapus setelah pengujian.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
