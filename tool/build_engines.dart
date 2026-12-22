import 'dart:io';

/// Jalankan dari folder Duodle. Android memerlukan cargo-ndk dan Rust target.
Future<void> main(List<String> args) async {
  final android = args.length == 1 && args.first == 'android';
  if (args.isNotEmpty && !android) {
    stderr.writeln('dart run tool/build_engines.dart [android]');
    exitCode = 2;
    return;
  }
  final root = Directory.current;
  for (final repo in ['kompak', 'krippqc']) {
    final dir = Directory('packages/$repo/bindings/flutter/rust');
    if (!File.fromUri(dir.uri.resolve('Cargo.toml')).existsSync()) {
      throw StateError(
        'Periksa packages/$repo. Jalankan git submodule update --init --recursive.',
      );
    }
    final cmd = [
      if (android) ...[
        'ndk',
        '-t',
        'arm64-v8a',
        '-t',
        'x86_64',
        '--platform',
        '24',
        '-o',
        root.uri.resolve('android/app/src/main/jniLibs').toFilePath(),
      ],
      'build',
      '--release',
      '--locked',
      if (!android) ...['--target-dir', 'target'],
    ];
    stdout.writeln('$repo → cargo ${cmd.join(" ")}');
    final job = await Process.start(
      'cargo',
      cmd,
      workingDirectory: dir.path,
      mode: ProcessStartMode.inheritStdio,
    );
    final result = await job.exitCode;
    if (result != 0) {
      exitCode = result;
      return;
    }
  }
}
