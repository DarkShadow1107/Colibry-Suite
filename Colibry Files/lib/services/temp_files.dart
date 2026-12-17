import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Short-lived files used to open or install content from the network.
///
/// Nothing here touches the user's visible storage: files live in the app
/// cache under `colibry-open/` and are removed on the next launch (and after
/// installs, where Android has copied the APK into its own installer session).
class TempFiles {
  static const Duration _maxAge = Duration(hours: 12);

  static Future<Directory> _root() async {
    final cache = await getTemporaryDirectory();
    final root = Directory(p.join(cache.path, 'colibry-open'));
    await root.create(recursive: true);
    return root;
  }

  /// A fresh folder for one download. Call [cleanup] when it is no longer used.
  static Future<Directory> staging() async {
    final root = await _root();
    return root.createTemp('open-');
  }

  /// Removes staging folders left by earlier sessions. Safe to call at start.
  static Future<void> purgeStale() async {
    try {
      final root = await _root();
      final cutoff = DateTime.now().subtract(_maxAge);
      await for (final entity in root.list(followLinks: false)) {
        try {
          if (entity is! Directory) continue;
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete(recursive: true);
          }
        } catch (error) {
          debugPrint('Files: could not purge ${entity.path}: $error');
        }
      }
    } catch (error) {
      debugPrint('Files: temp cleanup failed: $error');
    }
  }

  /// Deletes one staging folder, ignoring an in-use file.
  static Future<void> cleanup(Directory? directory) async {
    if (directory == null) return;
    try {
      if (await directory.exists()) await directory.delete(recursive: true);
    } catch (error) {
      debugPrint('Files: could not remove ${directory.path}: $error');
    }
  }
}
