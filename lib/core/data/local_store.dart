import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';

export 'package:hive_ce/hive.dart' show Box;

extension LocalJsonBox on Box<String> {
  Future<void> putJson(String key, Map<String, dynamic> value) =>
      LocalStore.putJson(this, key, value);

  Map<String, dynamic>? getJson(String key) =>
      LocalStore.decodeJson(get(key));
}

/// Thin, single-source wrapper around Hive CE (`Box<String>` JSON records).
/// Keeps zero codegen (`build_runner`) and zero extra native binaries.
abstract final class LocalStore {
  static String? _activePath;

  static String _hash(String input) =>
      sha256.convert(utf8.encode(input)).toString().substring(0, 16);

  static String roomBoxName(String user, String room) =>
      'duodle_room_${_hash('$user|$room')}';

  static String accountBoxName(String user) => 'duodle_acct_${_hash(user)}';

  static Future<void> init({Directory? root}) async {
    final targetPath = root != null
        ? root.path
        : '${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}duodle_hive';
    if (_activePath == targetPath) return;
    if (_activePath != null) {
      await Hive.close();
    }
    await Directory(targetPath).create(recursive: true);
    Hive.init(targetPath);
    _activePath = targetPath;
  }

  static Future<Box<String>> openBox(String name, {Directory? root}) async {
    await init(root: root);
    if (Hive.isBoxOpen(name)) return Hive.box<String>(name);
    return Hive.openBox<String>(name);
  }

  static Future<void> putJson(
    Box<String> box,
    String key,
    Map<String, dynamic> value,
  ) => box.put(key, jsonEncode(value));

  static Map<String, dynamic>? decodeJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> closeBox(String name) async {
    if (Hive.isBoxOpen(name)) {
      await Hive.box<String>(name).close();
    }
  }

  static Future<void> deleteBox(String name, {Directory? root}) async {
    await init(root: root);
    if (Hive.isBoxOpen(name)) {
      await Hive.box<String>(name).deleteFromDisk();
    } else if (await Hive.boxExists(name)) {
      await Hive.deleteBoxFromDisk(name);
    }
  }

  /// Closes all open boxes and resets the active directory (used by tests).
  static Future<void> closeAll() async {
    await Hive.close();
    _activePath = null;
  }
}
