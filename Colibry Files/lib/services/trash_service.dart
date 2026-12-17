import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'file_service.dart';

/// An item that was moved to the trash instead of being deleted at once.
class TrashEntry {
  final String id;
  final String originalPath;
  final String name;
  final bool isDirectory;
  final int size;
  final DateTime deletedAt;
  bool get recovered => originalPath.isEmpty;

  const TrashEntry({
    required this.id,
    required this.originalPath,
    required this.name,
    required this.isDirectory,
    required this.size,
    required this.deletedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'originalPath': originalPath,
    'name': name,
    'isDirectory': isDirectory,
    'size': size,
    'deletedAt': deletedAt.toIso8601String(),
  };

  static TrashEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      final map = Map<String, dynamic>.from(raw);
      return TrashEntry(
        id: map['id'] as String,
        originalPath: map['originalPath'] as String,
        name: map['name'] as String,
        isDirectory: map['isDirectory'] as bool? ?? false,
        size: (map['size'] as num?)?.toInt() ?? 0,
        deletedAt: DateTime.parse(map['deletedAt'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  String get formattedSize {
    if (isDirectory) return 'Folder';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Whole days left before the retention policy erases this entry.
  int daysLeft(int retentionDays) {
    if (retentionDays <= 0) return 0;
    final expires = deletedAt.add(Duration(days: retentionDays));
    final remaining = expires.difference(DateTime.now());
    if (remaining.isNegative) return 0;
    return (remaining.inMilliseconds / Duration.millisecondsPerDay).ceil();
  }
}

/// A trash folder in the app's private storage, named `.trash` from the start.
///
/// Each payload lives in `.trash/<id>/<name>`. Write its sibling `<id>.json`
/// before moving, so a failed metadata write always leaves the source intact.
/// The payload directories are authoritative, including for old installations
/// whose shared index.json never made it to disk.
class TrashService {
  static const int defaultRetentionDays = 30;
  static const List<int> retentionOptions = [0, 7, 14, 30, 60, 90];

  static Future<void> _queue = Future<void>.value();
  static Directory? _cachedRoot;

  @visibleForTesting
  static void setRootForTesting(Directory? root) => _cachedRoot = root;

  static Future<T> _serial<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// The most recent failure, for a user-facing message.
  static String? lastError;

  /// Canonical app-private root.
  ///
  /// `getApplicationSupportDirectory()` returns `/data/user/0/...`, and
  /// `/data/user/0` is a symlink to `/data/data` on Android. FileService's
  /// symlink guard (correctly) refuses such paths, so the trash resolves the
  /// real path once and every operation below uses it.
  static Future<Directory> _root() async {
    final cached = _cachedRoot;
    if (cached != null) return cached;
    final support = await getApplicationSupportDirectory();
    final canonical = await Directory(support.path).resolveSymbolicLinks();
    final root = Directory(p.join(canonical, '.trash'));
    final legacy = Directory(p.join(canonical, 'trash'));
    if (await legacy.exists()) {
      if (!await root.exists()) {
        await legacy.rename(root.path);
      } else {
        // A previous migration may have stopped after creating .trash.
        final old = await _legacyIndex(legacy);
        await for (final folder in legacy.list(followLinks: false)) {
          if (folder is! Directory) continue;
          final id = p.basename(folder.path);
          final target = p.join(root.path, id);
          if (await Directory(target).exists()) continue;
          final entry = old[id];
          if (entry != null) await _save(root, entry);
          await folder.rename(target);
        }
      }
    }
    await root.create(recursive: true);
    _cachedRoot = root;
    return root;
  }

  static Future<Object?> _readJson(File file) async {
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      return null;
    }
  }

  static Future<Map<String, TrashEntry>> _legacyIndex(Directory root) async {
    final file = File(p.join(root.path, 'index.json'));
    if (!await file.exists()) return {};
    final raw = await _readJson(file);
    if (raw is! List) return {};
    return {
      for (final e in raw.map(TrashEntry.fromJson).whereType<TrashEntry>())
        e.id: e,
    };
  }

  static Future<void> _save(Directory root, TrashEntry entry) async {
    final file = File(p.join(root.path, '${entry.id}.json'));
    await file.writeAsString(jsonEncode(entry.toJson()), flush: true);
  }

  static Future<TrashEntry?> _readFolder(
    Directory folder,
    TrashEntry? legacy,
    bool hasMetadata,
  ) async {
    final id = p.basename(folder.path);
    final entry = hasMetadata
        ? TrashEntry.fromJson(await _readJson(File('${folder.path}.json')))
        : legacy;
    final children = await folder.list(followLinks: false).toList();
    if (children.length != 1 || children.single is Link) return null;
    final payload = children.single;
    final name = p.basename(payload.path);
    if (entry != null &&
        entry.id == id &&
        entry.name == name &&
        entry.isDirectory == (payload is Directory) &&
        p.isAbsolute(entry.originalPath) &&
        p.basename(entry.originalPath) == name) {
      return entry;
    }
    // Older versions lost the original path on first use. Never guess it or
    // expire these files before the user has a chance to recover them.
    final stat = await folder.stat();
    return TrashEntry(
      id: id,
      name: name,
      originalPath: '',
      isDirectory: payload is Directory,
      size: payload is File ? await payload.length() : 0,
      deletedAt: stat.modified,
    );
  }

  static Future<List<TrashEntry>> list({int? retentionDays}) =>
      _serial(() async {
        final entries = await _scan();
        if (retentionDays != null) await _purge(entries, retentionDays);
        return entries;
      });

  static Future<List<TrashEntry>> _scan() async {
    final root = await _root();
    final legacy = await _legacyIndex(root);
    final contents = await root.list(followLinks: false).toList();
    final metadata = contents.whereType<File>().map((e) => e.path).toSet();
    final entries = <TrashEntry>[];
    final batch = <Future<TrashEntry?>>[];
    Future<void> flush() async {
      entries.addAll((await Future.wait(batch)).whereType<TrashEntry>());
      batch.clear();
    }

    for (final folder in contents.whereType<Directory>()) {
      batch.add(
        _readFolder(
          folder,
          legacy[p.basename(folder.path)],
          metadata.contains('${folder.path}.json'),
        ),
      );
      if (batch.length == 8) await flush();
    }
    await flush();
    entries.sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return entries;
  }

  /// Moves [path] to the trash. Returns the new entry, or `null` if the item
  /// could not be moved; [lastError] then explains why.
  static Future<TrashEntry?> moveToTrash(String path) =>
      _serial(() => _move(path));

  static Future<TrashEntry?> _move(String path) async {
    lastError = null;
    if (path.trim().isEmpty || !p.isAbsolute(path)) {
      lastError = 'The item has no path.';
      return null;
    }
    try {
      final root = await _root();
      final normalized = p.normalize(path);
      if (p.isWithin(root.path, normalized) ||
          normalized == root.path ||
          p.isWithin(normalized, root.path)) {
        lastError = 'This item is already in the trash.';
        return null;
      }
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        lastError = 'The item no longer exists.';
        return null;
      }
      if (!await FileService.canTransfer(path)) {
        lastError = 'Protected paths and links cannot be moved to Trash.';
        return null;
      }
      final isDirectory = type == FileSystemEntityType.directory;
      final entity = isDirectory ? Directory(path) : File(path);
      final stat = await entity.stat();
      final name = p.basename(path);
      if (name.isEmpty) {
        lastError = 'The item has an unusable name.';
        return null;
      }
      final payloadDirectory = await root.createTemp('item-');
      final entry = TrashEntry(
        id: p.basename(payloadDirectory.path),
        originalPath: path,
        name: name,
        isDirectory: isDirectory,
        size: isDirectory ? 0 : stat.size,
        deletedAt: DateTime.now(),
      );
      try {
        await _save(root, entry);
      } catch (_) {
        await _deleteQuietly(payloadDirectory.path);
        await _deleteQuietly('${payloadDirectory.path}.json');
        rethrow;
      }
      final target = p.join(payloadDirectory.path, name);

      var moved = false;
      try {
        // Same filesystem: an instant rename, no copy and no extra space.
        await entity.rename(target);
        moved = true;
      } catch (_) {
        // Different filesystem (or a permission limit): copy, then remove.
      }
      if (!moved) {
        final copied = isDirectory
            ? await FileService.copyDirectory(path, payloadDirectory.path)
            : await FileService.copyFile(path, payloadDirectory.path);
        if (!copied) {
          await _deleteQuietly(payloadDirectory.path);
          await _deleteQuietly('${payloadDirectory.path}.json');
          lastError = 'The item could not be copied to the trash.';
          return null;
        }
        final removed = isDirectory
            ? await FileService.deleteDirectory(path)
            : await FileService.deleteFile(path);
        if (!removed) {
          // Recursive removal may already have removed some children.
          lastError =
              'A copy is in Trash, but the original could not be fully removed.';
          return null;
        }
      }

      return entry;
    } catch (error) {
      debugPrint('Files: could not move $path to the trash: $error');
      lastError = error is FileSystemException
          ? (error.osError?.message ?? error.message)
          : 'The move failed.';
      return null;
    }
  }

  static Future<String> _payloadPath(TrashEntry entry) async {
    final root = await _root();
    for (final part in [entry.id, entry.name]) {
      if (part.isEmpty ||
          part == '.' ||
          part == '..' ||
          p.basename(part) != part ||
          p.isAbsolute(part)) {
        throw const FileSystemException('Invalid trash path');
      }
    }
    final path = p.join(root.path, entry.id, entry.name);
    if (!await FileService.canTransfer(path)) {
      throw const FileSystemException('Unsafe trash path');
    }
    return path;
  }

  /// Restores an entry to its original folder. If that name is taken, a free
  /// suffix is used instead of overwriting the existing item.
  static Future<String?> restore(TrashEntry entry) =>
      _serial(() => _restore(entry));

  static Future<String?> _restore(TrashEntry entry) async {
    try {
      final payload = await _payloadPath(entry);
      final type = await FileSystemEntity.type(payload, followLinks: false);
      if (type !=
          (entry.isDirectory
              ? FileSystemEntityType.directory
              : FileSystemEntityType.file)) {
        return null;
      }
      final parent = Directory(
        entry.recovered
            ? p.join(await FileService.getInternalStoragePath(), 'Download')
            : p.dirname(entry.originalPath),
      );
      if (!await FileService.canTransfer(p.join(parent.path, entry.name))) {
        return null;
      }
      if (!await parent.exists()) await parent.create(recursive: true);
      var destination = p.join(parent.path, entry.name);
      if (await FileSystemEntity.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        final extension = entry.isDirectory ? '' : p.extension(entry.name);
        final stem = entry.isDirectory
            ? entry.name
            : entry.name.substring(0, entry.name.length - extension.length);
        for (var index = 1; index < 10000; index++) {
          final candidate = p.join(parent.path, '$stem ($index)$extension');
          if (await FileSystemEntity.type(candidate, followLinks: false) ==
              FileSystemEntityType.notFound) {
            destination = candidate;
            break;
          }
        }
        if (destination == p.join(parent.path, entry.name)) return null;
      }

      var restored = false;
      try {
        if (entry.isDirectory) {
          await Directory(payload).rename(destination);
        } else {
          await File(payload).rename(destination);
        }
        restored = true;
      } catch (_) {
        // Copy across filesystems, then remove the trash payload.
      }
      if (!restored) {
        // FileService picks the first free name in the destination folder,
        // which is the same `destination` chosen above.
        final copied = entry.isDirectory
            ? await FileService.copyDirectory(payload, p.dirname(destination))
            : await FileService.copyFile(payload, p.dirname(destination));
        if (!copied) return null;
        if (entry.isDirectory) {
          await Directory(payload).delete(recursive: true);
        } else {
          await File(payload).delete();
        }
      }
      await _dropEntry(entry);
      return destination;
    } catch (error) {
      debugPrint('Files: could not restore $entry: $error');
      return null;
    }
  }

  static Future<bool> deleteForever(TrashEntry entry) =>
      _serial(() => _erase(entry));

  static Future<bool> _erase(TrashEntry entry) async {
    try {
      final payload = await _payloadPath(entry);
      final type = await FileSystemEntity.type(payload, followLinks: false);
      var removed = true;
      if (type == FileSystemEntityType.directory) {
        removed = await FileService.deleteDirectory(payload);
      } else if (type == FileSystemEntityType.file) {
        removed = await FileService.deleteFile(payload);
      }
      if (!removed) return false;
      await _dropEntry(entry);
      return true;
    } catch (error) {
      debugPrint('Files: could not erase $entry: $error');
      return false;
    }
  }

  static Future<void> empty() => _serial(() async {
    for (final entry in await _scan()) {
      await _erase(entry);
    }
  });

  /// Unindexed items are only erased by explicit user action.
  static Future<int> purgeExpired(int retentionDays) => _serial(() async {
    return _purge(await _scan(), retentionDays);
  });

  static Future<int> _purge(List<TrashEntry> entries, int retentionDays) async {
    final cutoff = DateTime.now().subtract(Duration(days: retentionDays));
    final purged = <String>{};
    for (final entry in entries) {
      if (!entry.recovered && entry.deletedAt.isBefore(cutoff)) {
        if (await _erase(entry)) purged.add(entry.id);
      }
    }
    if (purged.isNotEmpty) entries.removeWhere((e) => purged.contains(e.id));
    return purged.length;
  }

  static Future<void> _dropEntry(TrashEntry entry) async {
    final root = await _root();
    final folder = Directory(p.join(root.path, entry.id));
    if (await folder.exists()) await folder.delete();
    await _deleteQuietly('${folder.path}.json');
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final directory = Directory(path);
      if (await directory.exists()) {
        await directory.delete(recursive: true);
        return;
      }
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('Files: could not clean up $path: $error');
    }
  }
}
