import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/file_item.dart';

class FileOperationToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;

  void throwIfCancelled() {
    if (_cancelled) throw const FileOperationCancelled();
  }
}

class FileOperationCancelled implements Exception {
  const FileOperationCancelled();
}

/// Shared limits for recursive filesystem work. A cancellation token stops
/// work cooperatively; the remaining limits keep an unexpected directory tree
/// from turning a user action into an unbounded scan.
class FileScanBudget {
  final int maxDirectories;
  final int maxEntries;
  final Duration maxDuration;
  final DateTime _deadline;
  int directoriesScanned = 0;
  int entriesScanned = 0;
  bool truncated = false;

  FileScanBudget({
    this.maxDirectories = 10000,
    this.maxEntries = 100000,
    this.maxDuration = const Duration(seconds: 10),
  }) : _deadline = DateTime.now().add(maxDuration);

  bool _withinBudget(FileOperationToken? token) {
    if (token?.isCancelled == true) return false;
    if (DateTime.now().isAfter(_deadline)) {
      truncated = true;
      return false;
    }
    return true;
  }

  bool enterDirectory(FileOperationToken? token) {
    if (!_withinBudget(token)) return false;
    if (directoriesScanned >= maxDirectories) {
      truncated = true;
      return false;
    }
    directoriesScanned++;
    return true;
  }

  bool visitEntry(FileOperationToken? token) {
    if (!_withinBudget(token)) return false;
    if (entriesScanned >= maxEntries) {
      truncated = true;
      return false;
    }
    entriesScanned++;
    return true;
  }
}

class StorageInfo {
  final int totalSpace;
  final int usedSpace;
  final int freeSpace;
  final String path;

  const StorageInfo({
    required this.totalSpace,
    required this.usedSpace,
    required this.freeSpace,
    this.path = '',
  });

  String get formattedTotal => _formatBytes(totalSpace);
  String get formattedUsed => _formatBytes(usedSpace);
  String get formattedFree => _formatBytes(freeSpace);
  double get usedPercent =>
      totalSpace > 0 ? (usedSpace / totalSpace).clamp(0.0, 1.0).toDouble() : 0;

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class FileService {
  static const MethodChannel _storageChannel = MethodChannel(
    'com.colibry.files/storage',
  );

  static bool _permissionGranted = false;

  static bool get permissionGranted => _permissionGranted;

  static Future<bool> requestStoragePermission() async {
    try {
      if (await Permission.manageExternalStorage.isGranted) {
        _permissionGranted = true;
        return true;
      }

      if (Platform.isAndroid) {
        final androidInfo = await _getAndroidInfo();

        if (androidInfo >= 30) {
          final status = await Permission.manageExternalStorage.request();
          _permissionGranted = status.isGranted;
          return status.isGranted;
        } else {
          final storage = await Permission.storage.request();
          _permissionGranted = storage.isGranted;
          return storage.isGranted;
        }
      }

      _permissionGranted = true;
      return true;
    } catch (e) {
      debugPrint('Storage permission error: $e');
      return false;
    }
  }

  static Future<bool> hasStoragePermission() async {
    if (!Platform.isAndroid) return true;
    try {
      if (await Permission.manageExternalStorage.isGranted) {
        _permissionGranted = true;
        return true;
      }
      if (await Permission.storage.isGranted) {
        _permissionGranted = true;
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<int> _getAndroidInfo() async {
    try {
      return int.parse(
        await _storageChannel.invokeMethod<String>('getSdkInt') ?? '0',
      );
    } catch (_) {
      return 0;
    }
  }

  static Future<bool> openManageStorageSettings() async {
    try {
      if (!Platform.isAndroid) return false;
      return await _storageChannel.invokeMethod<bool>(
            'openManageStorageSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Open settings error: $e');
      return false;
    }
  }

  /// Whether Android lets this app prompt to install an APK. Before Android 8
  /// the "unknown sources" switch is global, so the system installer handles it.
  static Future<bool> canRequestPackageInstalls() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _storageChannel.invokeMethod<bool>(
            'canRequestPackageInstalls',
          ) ??
          false;
    } catch (e) {
      debugPrint('Install permission check error: $e');
      return false;
    }
  }

  static Future<bool> openInstallSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _storageChannel.invokeMethod<bool>(
            'openInstallSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Open install settings error: $e');
      return false;
    }
  }

  static Future<bool> installApk(String path) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _storageChannel.invokeMethod<bool>(
            'installApk',
            {'path': path},
          ) ??
          false;
    } catch (e) {
      debugPrint('Install APK error: $e');
      return false;
    }
  }

  /// Installs an APK without keeping it: Android copies it into its own
  /// installer session and the file at [path] is deleted right away.
  static Future<bool> installApkTemporarily(String path) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _storageChannel.invokeMethod<bool>(
            'installApkTemporarily',
            {'path': path},
          ) ??
          false;
    } catch (e) {
      debugPrint('Temporary install error: $e');
      return false;
    }
  }

  /// Whether a name is a single Android installer package that
  /// [installApkTemporarily] can hand to the PackageInstaller.
  static bool isInstallerName(String name) => name.toLowerCase().endsWith('.apk');

  // ── Persistent directory cache ───────────────────────────────────

  static String get _cacheDir =>
      '${Directory.systemTemp.path}/zenith_files_cache';
  static const _directoryCacheMaxAge = Duration(minutes: 5);
  static final Map<String, Future<void>> _cacheWriteQueue = {};

  static String _cacheKeyForPath(String path, {required bool showHidden}) {
    // Base64 avoids collisions between paths and keeps long/odd paths out of
    // the filename. The visibility setting is part of the cache identity.
    final encoded = base64Url.encode(utf8.encode(path));
    final visibility = showHidden ? 'hidden' : 'visible';
    return '$_cacheDir/${visibility}_$encoded.json';
  }

  /// Loads a previously-saved directory listing.  Returns `null` if no
  /// cache exists or it is stale (> 5 minutes old).
  static Future<List<FileItem>?> loadDirectoryCache(
    String path, {
    bool showHidden = false,
  }) async {
    try {
      final file = File(_cacheKeyForPath(path, showHidden: showHidden));
      final stat = await file.stat();
      if (stat.type != FileSystemEntityType.file ||
          DateTime.now().difference(stat.modified) > _directoryCacheMaxAge) {
        return null;
      }

      final json = await file.readAsString();
      return json.length < 128 * 1024
          ? _decodeListing(json)
          : await compute(_decodeListing, json);
    } catch (e) {
      debugPrint('Files: cache load failed for $path: $e');
      return null;
    }
  }

  static List<FileItem>? _decodeListing(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! List) return null;
    return decoded
        .map(_fileItemFromMap)
        .whereType<FileItem>()
        .toList(growable: false);
  }

  static String _encodeListing(List<FileItem> items) =>
      jsonEncode(items.map(_fileItemToMap).toList(growable: false));

  /// Persists a directory listing so reopening the folder is instant.
  static Future<void> saveDirectoryCache(
    String path,
    List<FileItem> items, {
    bool showHidden = false,
  }) async {
    final cachePath = _cacheKeyForPath(path, showHidden: showHidden);
    final previous = _cacheWriteQueue[cachePath] ?? Future<void>.value();
    final write = previous.then<void>((_) async {
      try {
        final dir = Directory(_cacheDir);
        if (!await dir.exists()) await dir.create(recursive: true);
        final file = File(cachePath);
        final data = items.length < 512
            ? _encodeListing(items)
            : await compute(_encodeListing, items);
        final temp = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        await temp.writeAsString(data);
        await temp.rename(file.path);
      } catch (e) {
        debugPrint('Files: cache save failed for $path: $e');
      }
    });
    _cacheWriteQueue[cachePath] = write;
    try {
      await write;
    } finally {
      if (identical(_cacheWriteQueue[cachePath], write)) {
        _cacheWriteQueue.remove(cachePath);
      }
    }
  }

  static Future<void> invalidateDirectoryCache(String path) async {
    for (final showHidden in [false, true]) {
      final cachePath = _cacheKeyForPath(path, showHidden: showHidden);
      final previous = _cacheWriteQueue[cachePath] ?? Future<void>.value();
      final invalidation = previous.then<void>((_) async {
        try {
          final file = File(cachePath);
          if (await file.exists()) await file.delete();
        } catch (e) {
          debugPrint('Files: cache invalidation failed for $path: $e');
        }
      });
      _cacheWriteQueue[cachePath] = invalidation;
      try {
        await invalidation;
      } finally {
        if (identical(_cacheWriteQueue[cachePath], invalidation)) {
          _cacheWriteQueue.remove(cachePath);
        }
      }
    }
  }

  static Map<String, dynamic> _fileItemToMap(FileItem item) {
    return {
      'name': item.name,
      'path': item.path,
      'isDirectory': item.isDirectory,
      'size': item.size,
      'modifiedDate': item.modifiedDate.toIso8601String(),
      'extension': item.extension,
      'mimeType': item.mimeType,
      'isHidden': item.isHidden,
    };
  }

  static FileItem? _fileItemFromMap(Object? raw) {
    if (raw is! Map) return null;
    try {
      final m = Map<String, dynamic>.from(raw);
      return FileItem(
        name: m['name'] as String,
        path: m['path'] as String,
        isDirectory: m['isDirectory'] as bool,
        size: (m['size'] as num?)?.toInt() ?? 0,
        modifiedDate: DateTime.parse(m['modifiedDate'] as String),
        extension: m['extension'] as String,
        mimeType: m['mimeType'] as String,
        isHidden: m['isHidden'] as bool,
      );
    } catch (_) {
      return null;
    }
  }

  // ── Directory listing ────────────────────────────────────────────

  /// Reads metadata in bounded batches without retaining the directory stream
  /// alongside the completed listing.
  static Future<List<FileItem>> listDirectory(
    String path, {
    bool showHidden = false,
    bool sort = true,
    bool Function()? isCancelled,
  }) async {
    final dir = Directory(path);
    if (!await dir.exists() || await _pathContainsSymbolicLink(path)) {
      throw FileSystemException('Directory is unavailable or unsafe', path);
    }

    try {
      final items = <FileItem>[];
      final batch = <FileSystemEntity>[];
      Future<void> flushBatch() async {
        if (batch.isEmpty) return;
        items.addAll(await _readEntitiesBounded(batch, showHidden: showHidden));
        batch.clear();
      }

      await for (final entity in dir.list(followLinks: false)) {
        if (isCancelled?.call() == true) return [];
        if (entity is Link ||
            (!showHidden && p.basename(entity.path).startsWith('.'))) {
          continue;
        }
        batch.add(entity);
        if (batch.length == 64) await flushBatch();
      }
      await flushBatch();
      if (isCancelled?.call() == true) return [];
      if (sort) _sortItems(items);
      return items;
    } catch (e) {
      debugPrint('Error listing directory $path: $e');
      throw FileSystemException(
        'Unable to list directory',
        path,
        e is OSError ? e : null,
      );
    }
  }

  static Future<List<FileItem>> _readEntitiesBounded(
    List<FileSystemEntity> entities, {
    bool showHidden = false,
    int concurrency = 8,
  }) async {
    final results = List<FileItem?>.filled(entities.length, null);
    var nextIndex = 0;

    Future<void> worker() async {
      while (nextIndex < entities.length) {
        final index = nextIndex++;
        results[index] = await _readEntityAsync(
          entities[index],
          showHidden: showHidden,
        );
      }
    }

    final workerCount = concurrency.clamp(1, entities.length).toInt();
    final workers = List.generate(workerCount, (_) => worker());
    await Future.wait(workers);
    return results.whereType<FileItem>().toList(growable: false);
  }

  static Future<FileItem?> _readEntityAsync(
    FileSystemEntity entity, {
    bool showHidden = false,
  }) async {
    final name = p.basename(entity.path);
    if (!showHidden && name.startsWith('.')) return null;

    try {
      final stat = await entity.stat();
      // listDirectory already filtered links, so stat's type is the real type
      // and an extra FileSystemEntity.type() syscall is unnecessary.
      if (stat.type == FileSystemEntityType.notFound ||
          stat.type == FileSystemEntityType.link) {
        return null;
      }
      return FileItem.fromFileStat(entity, stat);
    } catch (e) {
      debugPrint('Error reading entity ${entity.path}: $e');
      return null;
    }
  }

  static void _sortItems(List<FileItem> items) {
    items.sort((a, b) {
      if (a.isDirectory && !b.isDirectory) return -1;
      if (!a.isDirectory && b.isDirectory) return 1;
      final byName = a.sortName.compareTo(b.sortName);
      return byName == 0 ? a.name.compareTo(b.name) : byName;
    });
  }

  static Future<StorageInfo?> getStorageInfo([String? path]) async {
    try {
      if (Platform.isAndroid) {
        final result = await _storageChannel.invokeMapMethod<String, dynamic>(
          'getStorageInfo',
          {'path': path},
        );
        if (result != null && result['error'] == null) {
          return StorageInfo(
            totalSpace: (result['totalSpace'] as num?)?.toInt() ?? 0,
            usedSpace: (result['usedSpace'] as num?)?.toInt() ?? 0,
            freeSpace: (result['freeSpace'] as num?)?.toInt() ?? 0,
            path: (result['path'] as String?) ?? '',
          );
        }
      }
      return await _getStorageInfoFallback(path);
    } catch (e) {
      debugPrint('Error getting storage info: $e');
      return await _getStorageInfoFallback(path);
    }
  }

  static Future<StorageInfo?> _getStorageInfoFallback([String? path]) async {
    try {
      final target = path ?? await getInternalStoragePath();
      final dir = Directory(target);
      if (!await dir.exists()) return null;
      // A directory's FileStat.size is not filesystem capacity. Returning
      // null is safer than presenting an inode size as disk usage when the
      // platform channel is unavailable.
      return null;
    } catch (e) {
      debugPrint('Error getting fallback storage info: $e');
      return null;
    }
  }

  static Future<String> getInternalStoragePath() async {
    if (Platform.isAndroid) {
      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          final parts = extDir.path.split('/');
          for (var i = parts.length - 1; i >= 0; i--) {
            if (parts[i] == 'Android') {
              return parts.sublist(0, i).join('/');
            }
          }
        }
      } catch (e) {
        debugPrint('Error getting external storage: $e');
      }
      return '/storage/emulated/0';
    }
    try {
      return (await getApplicationDocumentsDirectory()).path;
    } catch (e) {
      debugPrint('Error getting application storage path: $e');
      return Directory.current.path;
    }
  }

  static Future<List<StorageLocation>> getStorageDirectories() async {
    final locations = <StorageLocation>[];

    if (Platform.isAndroid) {
      try {
        final paths = await _storageChannel.invokeListMethod<String>(
          'getExternalStoragePaths',
        );
        if (paths != null) {
          for (final path in paths) {
            final name = _locationNameFromPath(path);
            final isPrimary =
                path == '/storage/emulated/0' ||
                path.endsWith('/emulated/0') ||
                (paths.isNotEmpty && path == paths.first);
            locations.add(
              StorageLocation(
                path: path,
                name: isPrimary ? 'Internal Storage' : name,
                isPrimary: isPrimary,
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('Error getting storage directories from channel: $e');
      }
    }

    if (locations.isEmpty) {
      try {
        final root = Directory('/storage');
        if (await root.exists()) {
          await for (final entity in root.list(followLinks: false)) {
            if (entity is Directory) {
              final name = p.basename(entity.path);
              if (name != 'self' && name != 'emulated') {
                locations.add(
                  StorageLocation(
                    path: entity.path,
                    name: name.toUpperCase(),
                    isPrimary: false,
                  ),
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error scanning storage directories: $e');
      }
    }

    final primaryPath = await getInternalStoragePath();
    if (!locations.any(
      (l) =>
          l.path == primaryPath ||
          (Platform.isAndroid && l.path.contains('emulated/0')),
    )) {
      locations.insert(
        0,
        StorageLocation(
          path: primaryPath,
          name: Platform.isAndroid ? 'Internal Storage' : 'App Storage',
          isPrimary: true,
        ),
      );
    } else {
      locations.sort((a, b) {
        if (a.isPrimary && !b.isPrimary) return -1;
        if (!a.isPrimary && b.isPrimary) return 1;
        return a.name.compareTo(b.name);
      });
    }

    return locations;
  }

  static String _locationNameFromPath(String path) {
    final base = p.basename(path);
    if (base.isEmpty || base == '0') {
      return 'Internal Storage';
    }
    return base.toUpperCase();
  }

  static String _normalizedPath(String path) {
    var normalized = p.normalize(path).replaceAll('\\', '/');
    while (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  static bool _isSameOrDescendant(String parent, String candidate) {
    final normalizedParent = _normalizedPath(parent);
    final normalizedCandidate = _normalizedPath(candidate);
    if (normalizedParent == '/') return normalizedCandidate.startsWith('/');
    return normalizedCandidate == normalizedParent ||
        normalizedCandidate.startsWith('$normalizedParent/');
  }

  static bool _isProtectedPath(String path) {
    final normalized = _normalizedPath(path);
    final isFilesystemRoot = p.dirname(normalized) == normalized;
    return isFilesystemRoot ||
        normalized == '/' ||
        normalized == '/storage' ||
        normalized == '/storage/emulated/0';
  }

  /// Checks every existing component without following links. Checking only
  /// the final entity is insufficient because a linked parent can redirect a
  /// seemingly safe path outside the directory the user selected.
  static Future<bool> _pathContainsSymbolicLink(String path) async {
    var current = _normalizedPath(path);
    while (true) {
      if (await FileSystemEntity.type(current, followLinks: false) ==
          FileSystemEntityType.link) {
        return true;
      }
      final parent = _normalizedPath(p.dirname(current));
      if (parent == current) return false;
      current = parent;
    }
  }

  static Future<bool> _isSafeMutationPath(
    String path, {
    bool rejectProtected = false,
  }) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    if (rejectProtected && _isProtectedPath(trimmed)) return false;
    return !(await _pathContainsSymbolicLink(trimmed));
  }

  static Future<bool> _ensureDestinationDirectory(String path) async {
    if (!await _isSafeMutationPath(path)) return false;
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.link ||
        (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.directory)) {
      return false;
    }
    if (type == FileSystemEntityType.notFound) {
      await Directory(path).create(recursive: true);
    }
    return true;
  }

  static Future<String?> _safeCanonicalPath(String path) async {
    if (!await _isSafeMutationPath(path)) return null;
    try {
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        final missingParts = <String>[p.basename(path)];
        var parentPath = p.dirname(path);
        while (await FileSystemEntity.type(parentPath, followLinks: false) ==
            FileSystemEntityType.notFound) {
          final nextParent = p.dirname(parentPath);
          if (nextParent == parentPath) return null;
          missingParts.add(p.basename(parentPath));
          parentPath = nextParent;
        }
        final parent = await Directory(parentPath).resolveSymbolicLinks();
        var resolved = parent;
        for (final part in missingParts.reversed) {
          resolved = p.join(resolved, part);
        }
        return _normalizedPath(resolved);
      }
      final entity = type == FileSystemEntityType.directory
          ? Directory(path)
          : File(path);
      return _normalizedPath(await entity.resolveSymbolicLinks());
    } catch (_) {
      return null;
    }
  }

  static bool _isSafeChildName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') return false;
    if (p.isAbsolute(trimmed) || p.basename(trimmed) != trimmed) return false;
    return !trimmed.contains('/') &&
        !trimmed.contains('\\') &&
        !trimmed.contains('\u0000');
  }

  static Future<String> _availableDestinationPath(
    String destinationDirectory,
    String name, {
    required bool isDirectory,
  }) async {
    final initial = p.join(destinationDirectory, name);
    final type = await FileSystemEntity.type(initial, followLinks: false);
    if (type == FileSystemEntityType.notFound) return initial;

    final extension = isDirectory ? '' : p.extension(name);
    final stem = isDirectory
        ? name
        : name.substring(0, name.length - extension.length);
    for (var index = 1; index < 10000; index++) {
      final candidate = p.join(
        destinationDirectory,
        '$stem ($index)$extension',
      );
      final candidateType = await FileSystemEntity.type(
        candidate,
        followLinks: false,
      );
      if (candidateType == FileSystemEntityType.notFound) return candidate;
    }
    throw FileSystemException(
      'Could not find an available destination',
      initial,
    );
  }

  static Future<FileItem?> getFileItem(String path) async {
    try {
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound ||
          type == FileSystemEntityType.link) {
        return null;
      }
      final entity = type == FileSystemEntityType.directory
          ? Directory(path)
          : File(path);
      final stat = await entity.stat();
      return FileItem.fromFileStat(entity, stat);
    } catch (e) {
      debugPrint('Error reading file item $path: $e');
      return null;
    }
  }

  static Future<String?> _copyFileToPath(
    File source,
    String destination,
  ) async {
    final temporary = File(
      '$destination.${DateTime.now().microsecondsSinceEpoch}.part',
    );
    try {
      if (await FileSystemEntity.type(temporary.path, followLinks: false) !=
              FileSystemEntityType.notFound ||
          await _pathContainsSymbolicLink(temporary.path)) {
        return null;
      }
      await source.copy(temporary.path);
      if (await FileSystemEntity.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        return null;
      }
      await temporary.rename(destination);
      return destination;
    } finally {
      if (await temporary.exists()) {
        try {
          await temporary.delete();
        } catch (_) {}
      }
    }
  }

  static Future<String?> _copyDirectoryAtomically(
    Directory source,
    String destinationDirectory,
  ) async {
    if (!await _isSafeMutationPath(source.path, rejectProtected: true)) {
      return null;
    }
    final sourceCanonical = await _safeCanonicalPath(source.path);
    final destinationBeforeCreate = await _safeCanonicalPath(
      destinationDirectory,
    );
    if (sourceCanonical == null ||
        (destinationBeforeCreate != null &&
            _isSameOrDescendant(sourceCanonical, destinationBeforeCreate)) ||
        _isSameOrDescendant(
          sourceCanonical,
          _normalizedPath(destinationDirectory),
        )) {
      return null;
    }
    if (!await _ensureDestinationDirectory(destinationDirectory)) return null;
    final destinationCanonical = await _safeCanonicalPath(destinationDirectory);
    if (destinationCanonical == null) return null;
    if (_isSameOrDescendant(sourceCanonical, destinationCanonical)) return null;

    final destination = await _availableDestinationPath(
      destinationDirectory,
      p.basename(source.path),
      isDirectory: true,
    );
    final staging = p.join(
      destinationDirectory,
      '.${p.basename(destination)}.${DateTime.now().microsecondsSinceEpoch}.part',
    );
    var committed = false;
    try {
      final stagingDirectory = Directory(staging);
      if (await FileSystemEntity.type(staging, followLinks: false) !=
              FileSystemEntityType.notFound ||
          await _pathContainsSymbolicLink(staging)) {
        return null;
      }
      await stagingDirectory.create();
      await _copyDirectoryContents(source, stagingDirectory);
      if (await FileSystemEntity.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        return null;
      }
      await stagingDirectory.rename(destination);
      committed = true;
      return destination;
    } finally {
      if (!committed) {
        try {
          final partial = Directory(staging);
          if (await partial.exists()) await partial.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  static Future<bool> deleteFile(String path) async {
    try {
      if (!await _isSafeMutationPath(path, rejectProtected: true)) {
        return false;
      }
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      final file = File(path);
      await file.delete();
      return await FileSystemEntity.type(path, followLinks: false) ==
          FileSystemEntityType.notFound;
    } catch (e) {
      debugPrint('Error deleting file $path: $e');
      return false;
    }
  }

  static Future<bool> deleteDirectory(
    String path, {
    bool recursive = true,
  }) async {
    try {
      if (!await _isSafeMutationPath(path, rejectProtected: true)) {
        return false;
      }
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.directory) {
        return false;
      }
      final dir = Directory(path);
      await dir.delete(recursive: recursive);
      return await FileSystemEntity.type(path, followLinks: false) ==
          FileSystemEntityType.notFound;
    } catch (e) {
      debugPrint('Error deleting directory $path: $e');
      return false;
    }
  }

  static Future<bool> canTransfer(String path) =>
      _isSafeMutationPath(path, rejectProtected: true);

  static Future<bool> copyFile(String src, String destDir) async {
    try {
      if (!await _isSafeMutationPath(src, rejectProtected: true) ||
          !await _ensureDestinationDirectory(destDir)) {
        return false;
      }
      final srcFile = File(src);
      if (await FileSystemEntity.type(src, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      final destPath = await _availableDestinationPath(
        destDir,
        p.basename(src),
        isDirectory: false,
      );
      return await _copyFileToPath(srcFile, destPath) != null;
    } catch (e) {
      debugPrint('Error copying file: $e');
      return false;
    }
  }

  static Future<bool> copyDirectory(String src, String destDir) async {
    try {
      if (await FileSystemEntity.type(src, followLinks: false) !=
          FileSystemEntityType.directory) {
        return false;
      }
      return await _copyDirectoryAtomically(Directory(src), destDir) != null;
    } catch (e) {
      debugPrint('Error copying directory: $e');
      return false;
    }
  }

  static Future<void> _copyDirectoryContents(
    Directory src,
    Directory dest,
  ) async {
    await for (final entity in src.list(followLinks: false)) {
      final newPath = p.join(dest.path, p.basename(entity.path));
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw FileSystemException(
          'Refusing to copy a symbolic link',
          entity.path,
        );
      }
      if (type == FileSystemEntityType.file) {
        if (entity is! File) {
          throw FileSystemException('Unsupported file entry', entity.path);
        }
        if (await FileSystemEntity.type(newPath, followLinks: false) ==
            FileSystemEntityType.link) {
          throw FileSystemException(
            'Refusing to overwrite a symbolic link',
            newPath,
          );
        }
        await entity.copy(newPath);
      } else if (type == FileSystemEntityType.directory) {
        final newDir = Directory(newPath);
        if (await FileSystemEntity.type(newPath, followLinks: false) ==
            FileSystemEntityType.link) {
          throw FileSystemException(
            'Refusing to recurse through a symbolic link',
            newPath,
          );
        }
        if (!await newDir.exists()) {
          await newDir.create(recursive: true);
        }
        await _copyDirectoryContents(entity as Directory, newDir);
      } else {
        throw FileSystemException('Unsupported filesystem entry', entity.path);
      }
    }
  }

  static Future<bool> moveFile(String src, String destDir) async {
    String? destinationPath;
    try {
      if (!await _isSafeMutationPath(src, rejectProtected: true) ||
          !await _ensureDestinationDirectory(destDir)) {
        return false;
      }
      if (await FileSystemEntity.type(src, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      final srcFile = File(src);
      final initialPath = p.join(destDir, p.basename(src));
      if (_normalizedPath(src) == _normalizedPath(initialPath)) return true;
      destinationPath = await _availableDestinationPath(
        destDir,
        p.basename(src),
        isDirectory: false,
      );
      await srcFile.rename(destinationPath);
      return true;
    } catch (e) {
      if (destinationPath == null) return false;
      final copied = await _copyFileToPath(File(src), destinationPath);
      if (copied == null) return false;
      if (await deleteFile(src)) return true;
      try {
        await File(copied).delete();
      } catch (_) {}
      debugPrint('Error moving file: source could not be removed after copy');
      return false;
    }
  }

  static Future<bool> moveDirectory(String src, String destDir) async {
    String? destinationPath;
    try {
      if (await FileSystemEntity.type(src, followLinks: false) !=
              FileSystemEntityType.directory ||
          !await _isSafeMutationPath(src, rejectProtected: true)) {
        return false;
      }
      final source = Directory(src);
      final sourceCanonical = await _safeCanonicalPath(src);
      final destinationBeforeCreate = await _safeCanonicalPath(destDir);
      if (sourceCanonical == null ||
          (destinationBeforeCreate != null &&
              _isSameOrDescendant(sourceCanonical, destinationBeforeCreate)) ||
          _isSameOrDescendant(sourceCanonical, _normalizedPath(destDir))) {
        return false;
      }
      if (!await _ensureDestinationDirectory(destDir)) return false;
      final destinationCanonical = await _safeCanonicalPath(destDir);
      if (destinationCanonical == null) return false;
      if (_isSameOrDescendant(sourceCanonical, destinationCanonical)) {
        return false;
      }
      final initialPath = p.join(destDir, p.basename(src));
      if (_normalizedPath(src) == _normalizedPath(initialPath)) return true;
      destinationPath = await _availableDestinationPath(
        destDir,
        p.basename(src),
        isDirectory: true,
      );
      await source.rename(destinationPath);
      return true;
    } catch (e) {
      if (destinationPath == null) return false;
      final copied = await _copyDirectoryAtomically(Directory(src), destDir);
      if (copied == null) return false;
      if (await deleteDirectory(src)) return true;
      try {
        await Directory(copied).delete(recursive: true);
      } catch (_) {}
      debugPrint(
        'Error moving directory: source could not be removed after copy',
      );
      return false;
    }
  }

  static Future<bool> renameFile(String oldPath, String newName) async {
    try {
      final trimmedName = newName.trim();
      if (!_isSafeChildName(trimmedName) ||
          !await _isSafeMutationPath(oldPath, rejectProtected: true)) {
        return false;
      }
      final type = await FileSystemEntity.type(oldPath, followLinks: false);
      if (type != FileSystemEntityType.file &&
          type != FileSystemEntityType.directory) {
        return false;
      }
      final entity = File(oldPath);
      final dir = p.dirname(oldPath);
      if (!await _ensureDestinationDirectory(dir)) return false;
      final newPath = p.join(dir, trimmedName);

      if (_normalizedPath(oldPath) == _normalizedPath(newPath)) return true;
      if (await FileSystemEntity.type(newPath, followLinks: false) !=
          FileSystemEntityType.notFound) {
        return false;
      }

      if (type == FileSystemEntityType.file) {
        await entity.rename(newPath);
        return true;
      }

      await Directory(oldPath).rename(newPath);
      return true;
    } catch (e) {
      debugPrint('Error renaming: $e');
      return false;
    }
  }

  static Future<bool> createFolder(String parentPath, String folderName) async {
    try {
      final trimmedName = folderName.trim();
      if (!_isSafeChildName(trimmedName) ||
          !await _isSafeMutationPath(parentPath)) {
        return false;
      }
      final parentType = await FileSystemEntity.type(
        parentPath,
        followLinks: false,
      );
      if (parentType != FileSystemEntityType.directory &&
          parentType != FileSystemEntityType.notFound) {
        return false;
      }
      final dir = Directory(p.join(parentPath, trimmedName));
      if (await _pathContainsSymbolicLink(dir.path) ||
          await FileSystemEntity.type(dir.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
        return false;
      }
      await dir.create(recursive: true);
      return true;
    } catch (e) {
      debugPrint('Error creating folder: $e');
      return false;
    }
  }

  static Future<bool> createFile(String parentPath, String fileName) async {
    try {
      final trimmedName = fileName.trim();
      if (!_isSafeChildName(trimmedName) ||
          !await _isSafeMutationPath(parentPath)) {
        return false;
      }
      final parentType = await FileSystemEntity.type(
        parentPath,
        followLinks: false,
      );
      if (parentType != FileSystemEntityType.directory &&
          parentType != FileSystemEntityType.notFound) {
        return false;
      }
      final file = File(p.join(parentPath, trimmedName));
      if (await _pathContainsSymbolicLink(file.path) ||
          await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
        return false;
      }
      await file.create(recursive: true, exclusive: true);
      return true;
    } catch (e) {
      debugPrint('Error creating file: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> getFileInfo(String path) async {
    try {
      final entity = File(path);
      final isDir = await Directory(path).exists();
      final stat = isDir ? await Directory(path).stat() : await entity.stat();

      return {
        'name': p.basename(path),
        'path': path,
        'isDirectory': isDir,
        'size': stat.size,
        'modified': stat.modified,
        'type': isDir
            ? 'Directory'
            : (p.extension(path).isEmpty ? 'Unknown' : p.extension(path)),
        'parent': p.dirname(path),
      };
    } catch (e) {
      debugPrint('Error getting file info: $e');
      return {};
    }
  }

  /// Returns a safe single-file archive name, always with a `.zip` suffix.
  /// Callers must join the result to a directory they already control.
  static String? normalizeCompressionName(String name) {
    final trimmed = name.trim();
    if (!_isSafeChildName(trimmed)) return null;
    if (trimmed.toLowerCase() == '.zip') return null;
    final normalized = trimmed.toLowerCase().endsWith('.zip')
        ? trimmed
        : '$trimmed.zip';
    final stem = p.basenameWithoutExtension(normalized).trim();
    if (stem.isEmpty || stem == '.' || stem == '..') return null;
    return normalized;
  }

  static Future<bool> compressFiles(
    List<String> paths,
    String outputPath,
  ) async {
    const maxArchiveEntrySize = 64 * 1024 * 1024;
    const maxArchiveSize = 512 * 1024 * 1024;
    const maxCompressedSize = 128 * 1024 * 1024;
    const maxArchiveEntries = 10000;
    ZipFileEncoder? encoder;
    String? temporaryPath;
    var encoderClosed = false;
    try {
      if (paths.isEmpty) return false;
      final rawOutputPath = outputPath.trim();
      if (rawOutputPath.isEmpty ||
          rawOutputPath.replaceAll('\\', '/').split('/').contains('..')) {
        return false;
      }
      final outputName = normalizeCompressionName(p.basename(rawOutputPath));
      if (outputName == null) return false;
      outputPath = p.join(p.dirname(rawOutputPath), outputName);
      if (!await _isSafeMutationPath(outputPath) ||
          !await _ensureDestinationDirectory(p.dirname(outputPath))) {
        return false;
      }
      if (await FileSystemEntity.type(outputPath, followLinks: false) !=
          FileSystemEntityType.notFound) {
        return false;
      }
      temporaryPath =
          '$outputPath.${DateTime.now().microsecondsSinceEpoch}.part';
      final budget = _ArchiveWriteBudget(
        maxEntrySize: maxArchiveEntrySize,
        maxTotalSize: maxArchiveSize,
        maxEntries: maxArchiveEntries,
      );
      encoder = ZipFileEncoder()..create(temporaryPath);

      for (final path in paths) {
        if (!await _isSafeMutationPath(path, rejectProtected: true)) {
          return false;
        }
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.link) {
          debugPrint('Files: refusing to archive a symbolic link: $path');
          return false;
        }
        final file = File(path);
        if (type == FileSystemEntityType.file) {
          final stat = await file.stat();
          budget.addFile(stat.size);
          await encoder.addFile(file, p.basename(path));
        } else if (type == FileSystemEntityType.directory) {
          final dir = Directory(path);
          await _addDirectoryToZip(encoder, dir, p.basename(path), budget);
        } else {
          return false;
        }
      }

      await encoder.close();
      encoderClosed = true;
      if (!await File(temporaryPath).exists() ||
          await File(temporaryPath).length() <= 0 ||
          await File(temporaryPath).length() > maxCompressedSize) {
        return false;
      }
      if (await FileSystemEntity.type(outputPath, followLinks: false) !=
          FileSystemEntityType.notFound) {
        return false;
      }
      await File(temporaryPath).rename(outputPath);
      temporaryPath = null;
      return true;
    } catch (e) {
      debugPrint('Error compressing files: $e');
      return false;
    } finally {
      if (encoder != null && !encoderClosed) {
        try {
          await encoder.close();
        } catch (_) {}
      }
      if (temporaryPath != null) {
        try {
          final temporaryFile = File(temporaryPath);
          if (await temporaryFile.exists()) await temporaryFile.delete();
        } catch (_) {}
      }
    }
  }

  static Future<void> _addDirectoryToZip(
    ZipFileEncoder encoder,
    Directory dir,
    String basePath,
    _ArchiveWriteBudget budget,
  ) async {
    budget.addEntry();
    encoder.addArchiveFile(ArchiveFile.directory(basePath));
    await for (final entity in dir.list(followLinks: false)) {
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw FileSystemException(
          'Refusing to archive a symbolic link',
          entity.path,
        );
      }
      final relativePath = '$basePath/${p.basename(entity.path)}';
      if (type == FileSystemEntityType.file && entity is File) {
        final stat = await entity.stat();
        budget.addFile(stat.size);
        await encoder.addFile(entity, relativePath);
      } else if (type == FileSystemEntityType.directory &&
          entity is Directory) {
        await _addDirectoryToZip(encoder, entity, relativePath, budget);
      } else {
        throw FileSystemException('Unsupported filesystem entry', entity.path);
      }
    }
  }

  static Future<bool> extractArchive(String archivePath, String destDir) async {
    // Decoder/stream APIs are synchronous even inside an async method. Keep
    // traversal/size protections and staging together on a worker isolate.
    return Isolate.run(() => _extractArchiveOnWorker(archivePath, destDir));
  }

  static Future<bool> _extractArchiveOnWorker(
    String archivePath,
    String destDir,
  ) async {
    const maxCompressedArchiveSize = 128 * 1024 * 1024;
    const maxExtractedArchiveSize = 512 * 1024 * 1024;
    const maxExtractedEntrySize = 64 * 1024 * 1024;
    const maxArchiveEntries = 10000;
    const maxArchivePathDepth = 32;
    var createdDestination = false;
    var extracted = false;
    Directory? temporaryDirectory;
    InputFileStream? input;
    Archive? archive;
    try {
      if (_isProtectedPath(destDir) ||
          !await _isSafeMutationPath(destDir) ||
          !await _isSafeMutationPath(archivePath)) {
        return false;
      }
      final file = File(archivePath);
      if (await FileSystemEntity.type(archivePath, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      if (!await file.exists()) return false;
      final stat = await file.stat();
      if (stat.size > maxCompressedArchiveSize) {
        debugPrint(
          'Files: refusing to extract an oversized archive: $archivePath',
        );
        return false;
      }

      final lowerPath = archivePath.toLowerCase();
      if (lowerPath.endsWith('.tar') ||
          lowerPath.endsWith('.tar.gz') ||
          lowerPath.endsWith('.tgz')) {
        return _extractTarArchive(
          archivePath,
          destDir,
          maxExtractedArchiveSize: maxExtractedArchiveSize,
          maxExtractedEntrySize: maxExtractedEntrySize,
          maxArchiveEntries: maxArchiveEntries,
          maxArchivePathDepth: maxArchivePathDepth,
        );
      }
      var archiveSourcePath = archivePath;
      if (lowerPath.endsWith('.tar.gz') || lowerPath.endsWith('.tgz')) {
        temporaryDirectory = await Directory.systemTemp.createTemp(
          'zenith_files_archive_',
        );
        archiveSourcePath = p.join(temporaryDirectory.path, 'archive.tar');
        input = InputFileStream(archivePath);
        final output = _LimitedOutputStream(
          archiveSourcePath,
          maxLength: maxExtractedArchiveSize,
        );
        try {
          const GZipDecoder().decodeStream(input, output);
        } finally {
          await output.close();
          await input.close();
          input = null;
        }
        if (await File(archiveSourcePath).length() > maxExtractedArchiveSize) {
          throw const FormatException('Compressed archive expands too far');
        }
      }

      var entryCount = 0;
      var declaredBytes = 0;
      final entryNames = <String>{};
      void validateEntry(ArchiveFile entry) {
        entryCount++;
        if (entryCount > maxArchiveEntries) {
          throw const FormatException('Archive contains too many entries');
        }

        final entryName = entry.name.replaceAll('\\', '/');
        final parts = entryName.split('/');
        final depth = parts
            .where((part) => part.isNotEmpty && part != '.')
            .length;
        if (entryName.isEmpty ||
            entryName.contains('\u0000') ||
            p.isAbsolute(entryName) ||
            entryName.startsWith('/') ||
            RegExp(r'^[A-Za-z]:').hasMatch(entryName) ||
            parts.any((part) => part == '..') ||
            depth > maxArchivePathDepth) {
          throw const FormatException('Archive contains an unsafe path');
        }
        if (entry.isSymbolicLink) {
          throw const FormatException('Archive contains a symbolic link');
        }

        final normalizedName = p.normalize(entryName);
        if (!entryNames.add(normalizedName)) {
          throw const FormatException('Archive contains duplicate paths');
        }
        if (entry.isFile) {
          if (entry.size < 0 ||
              entry.size > maxExtractedEntrySize ||
              declaredBytes > maxExtractedArchiveSize - entry.size) {
            throw const FormatException(
              'Archive expands beyond extraction limits',
            );
          }
          declaredBytes += entry.size;
        }
      }

      input = InputFileStream(archiveSourcePath);
      if (lowerPath.endsWith('.zip')) {
        archive = ZipDecoder().decodeStream(input, callback: validateEntry);
      } else if (lowerPath.endsWith('.tar')) {
        archive = TarDecoder().decodeStream(
          input,
          storeData: false,
          callback: validateEntry,
        );
      } else if (lowerPath.endsWith('.tar.gz') || lowerPath.endsWith('.tgz')) {
        archive = TarDecoder().decodeStream(
          input,
          storeData: false,
          callback: validateEntry,
        );
      } else {
        debugPrint('Files: unsupported archive format: $archivePath');
        return false;
      }

      final destDirectory = Directory(destDir);
      if (await FileSystemEntity.type(destDir, followLinks: false) ==
          FileSystemEntityType.link) {
        return false;
      }
      if (await destDirectory.exists()) return false;
      await destDirectory.create(recursive: true);
      createdDestination = true;
      final canonicalDestination = await destDirectory.resolveSymbolicLinks();
      var extractedBytes = 0;

      for (final entry in archive) {
        final entryName = entry.name.replaceAll('\\', '/');
        if (entry.isSymbolicLink) {
          throw const FormatException('Archive contains a symbolic link');
        }
        final outPath = p.normalize(p.join(canonicalDestination, entryName));
        if (!_isSameOrDescendant(canonicalDestination, outPath)) {
          debugPrint('Files: blocked archive path traversal: ${entry.name}');
          throw const FormatException('Archive path traversal');
        }
        if (await _containsSymbolicLink(canonicalDestination, outPath)) {
          throw const FormatException(
            'Archive destination contains a symbolic link',
          );
        }
        if (entry.isFile) {
          final outputFile = File(outPath);
          if (!await outputFile.parent.exists()) {
            await outputFile.parent.create(recursive: true);
          }
          final temporaryPath =
              '$outPath.${DateTime.now().microsecondsSinceEpoch}.part';
          final output = OutputFileStream(temporaryPath);
          try {
            entry.writeContent(output);
            await output.close();
            final actualSize = await File(temporaryPath).length();
            if (actualSize > maxExtractedEntrySize ||
                extractedBytes > maxExtractedArchiveSize - actualSize) {
              throw const FormatException(
                'Archive expands beyond extraction limits',
              );
            }
            extractedBytes += actualSize;
            await File(temporaryPath).rename(outPath);
          } finally {
            await output.close();
            final temporaryFile = File(temporaryPath);
            if (await temporaryFile.exists()) {
              await temporaryFile.delete();
            }
          }
        } else {
          final dir = Directory(outPath);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
        }
      }
      extracted = true;
      return true;
    } catch (e) {
      debugPrint('Error extracting archive: $e');
      return false;
    } finally {
      if (archive != null) {
        await archive.clear();
      }
      if (input != null) {
        await input.close();
      }
      if (temporaryDirectory != null && await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
      if (createdDestination && !extracted) {
        try {
          final destination = Directory(destDir);
          if (await destination.exists()) {
            await destination.delete(recursive: true);
          }
        } catch (e) {
          debugPrint('Files: archive cleanup failed for $destDir: $e');
        }
      }
    }
  }

  static Future<bool> _extractTarArchive(
    String archivePath,
    String destDir, {
    required int maxExtractedArchiveSize,
    required int maxExtractedEntrySize,
    required int maxArchiveEntries,
    required int maxArchivePathDepth,
  }) async {
    Directory? temporaryDirectory;
    var createdDestination = false;
    var extracted = false;
    try {
      var sourcePath = archivePath;
      final lowerPath = archivePath.toLowerCase();
      if (lowerPath.endsWith('.tar.gz') || lowerPath.endsWith('.tgz')) {
        temporaryDirectory = await Directory.systemTemp.createTemp(
          'zenith_files_archive_',
        );
        sourcePath = p.join(temporaryDirectory.path, 'archive.tar');
        final input = InputFileStream(archivePath);
        final output = _LimitedOutputStream(
          sourcePath,
          maxLength: maxExtractedArchiveSize,
        );
        try {
          const GZipDecoder().decodeStream(input, output);
        } finally {
          await output.close();
          await input.close();
        }
      }

      final destination = Directory(destDir);
      if (await FileSystemEntity.type(destDir, followLinks: false) ==
          FileSystemEntityType.link) {
        return false;
      }
      if (await destination.exists()) return false;
      await destination.create(recursive: true);
      createdDestination = true;
      final canonicalDestination = await destination.resolveSymbolicLinks();
      extracted = await _extractTarFile(
        sourcePath,
        canonicalDestination,
        maxExtractedArchiveSize: maxExtractedArchiveSize,
        maxExtractedEntrySize: maxExtractedEntrySize,
        maxArchiveEntries: maxArchiveEntries,
        maxArchivePathDepth: maxArchivePathDepth,
      );
      return extracted;
    } catch (error) {
      debugPrint('Error extracting tar archive: $error');
      return false;
    } finally {
      if (temporaryDirectory != null && await temporaryDirectory.exists()) {
        await temporaryDirectory.delete(recursive: true);
      }
      if (createdDestination && !extracted) {
        try {
          final destination = Directory(destDir);
          if (await destination.exists()) {
            await destination.delete(recursive: true);
          }
        } catch (error) {
          debugPrint('Files: tar archive cleanup failed for $destDir: $error');
        }
      }
    }
  }

  static Future<bool> _extractTarFile(
    String tarPath,
    String canonicalDestination, {
    required int maxExtractedArchiveSize,
    required int maxExtractedEntrySize,
    required int maxArchiveEntries,
    required int maxArchivePathDepth,
  }) async {
    final input = await File(tarPath).open();
    var entryCount = 0;
    var extractedBytes = 0;
    final names = <String>{};
    try {
      while (true) {
        final header = await _readTarBytes(input, 512);
        if (header.length < 512) return false;
        if (header.every((value) => value == 0)) return true;

        final name = _tarString(header, 0, 100);
        final prefix = _tarString(header, 345, 155);
        final entryName = prefix.isEmpty ? name : '$prefix/$name';
        final type = header[156];
        final size = _tarNumber(header, 124, 12);
        if (size < 0) return false;

        final normalizedName = _validateTarEntryName(
          entryName,
          maxArchivePathDepth,
        );
        entryCount++;
        if (entryCount > maxArchiveEntries || !names.add(normalizedName)) {
          return false;
        }

        final padding = (512 - (size % 512)) % 512;
        // PAX/GNU metadata is consumed but never extracted. Symlinks, hard
        // links, and special files are refused rather than recreated.
        final isMetadata = type == 120 || type == 76 || type == 103;
        if (type == 49 || type == 50 || (type >= 51 && type <= 54)) {
          return false;
        }
        if (isMetadata) {
          await _skipRandomAccessBytes(input, size + padding);
          continue;
        }
        if (size > maxExtractedEntrySize ||
            extractedBytes > maxExtractedArchiveSize - size) {
          return false;
        }

        final outputPath = p.normalize(
          p.join(canonicalDestination, normalizedName),
        );
        if (!_isSameOrDescendant(canonicalDestination, outputPath) ||
            await _containsSymbolicLink(canonicalDestination, outputPath)) {
          return false;
        }
        if (type == 53 || entryName.endsWith('/')) {
          if (size > 0) await _skipRandomAccessBytes(input, size);
          if (padding > 0) await _skipRandomAccessBytes(input, padding);
          await Directory(outputPath).create(recursive: true);
          continue;
        }
        if (type != 0 && type != 48) return false;

        final parent = Directory(p.dirname(outputPath));
        await parent.create(recursive: true);
        final temporaryPath =
            '$outputPath.${DateTime.now().microsecondsSinceEpoch}.part';
        final output = await File(temporaryPath).open(mode: FileMode.write);
        var remaining = size;
        try {
          while (remaining > 0) {
            final chunk = await input.read(min(remaining, 64 * 1024));
            if (chunk.isEmpty) return false;
            await output.writeFrom(chunk);
            remaining -= chunk.length;
          }
        } finally {
          await output.close();
        }
        if (padding > 0) await _skipRandomAccessBytes(input, padding);
        final actualSize = await File(temporaryPath).length();
        if (actualSize > maxExtractedEntrySize ||
            extractedBytes > maxExtractedArchiveSize - actualSize) {
          return false;
        }
        extractedBytes += actualSize;
        await File(temporaryPath).rename(outputPath);
      }
    } finally {
      await input.close();
    }
  }

  static Future<Uint8List> _readTarBytes(
    RandomAccessFile input,
    int count,
  ) async {
    return input.read(count);
  }

  static Future<void> _skipRandomAccessBytes(
    RandomAccessFile input,
    int count,
  ) async {
    if (count > 0) await input.setPosition(await input.position() + count);
  }

  static String _tarString(Uint8List bytes, int offset, int length) {
    final end = (offset + length).clamp(0, bytes.length).toInt();
    var actualEnd = offset;
    while (actualEnd < end && bytes[actualEnd] != 0) {
      actualEnd++;
    }
    return String.fromCharCodes(bytes.sublist(offset, actualEnd)).trim();
  }

  static int _tarNumber(Uint8List bytes, int offset, int length) {
    final value = _tarString(bytes, offset, length).trim();
    if (value.isEmpty) return 0;
    try {
      return int.parse(value, radix: 8);
    } catch (_) {
      return -1;
    }
  }

  static String _validateTarEntryName(String name, int maxDepth) {
    final entryName = name.replaceAll('\\', '/');
    final parts = entryName.split('/');
    final depth = parts.where((part) => part.isNotEmpty && part != '.').length;
    if (entryName.isEmpty ||
        entryName.contains('\u0000') ||
        p.isAbsolute(entryName) ||
        entryName.startsWith('/') ||
        RegExp(r'^[A-Za-z]:').hasMatch(entryName) ||
        parts.any((part) => part == '..') ||
        depth > maxDepth) {
      throw const FormatException('Archive contains an unsafe path');
    }
    return p.normalize(entryName);
  }

  static Future<bool> _containsSymbolicLink(String root, String target) async {
    var current = root;
    final relative = p.relative(target, from: root);
    if (relative == '.') return false;
    for (final part in p.split(relative)) {
      current = p.join(current, part);
      if (await FileSystemEntity.type(current, followLinks: false) ==
          FileSystemEntityType.link) {
        return true;
      }
    }
    return false;
  }

  static Future<List<FileItem>> searchFiles(
    String basePath,
    String query, {
    bool showHidden = false,
    int maxResults = 1000,
    int maxDirectories = 10000,
    int maxEntries = 100000,
    Duration maxDuration = const Duration(seconds: 10),
    FileOperationToken? token,
  }) async {
    final results = <FileItem>[];
    final budget = FileScanBudget(
      maxDirectories: maxDirectories,
      maxEntries: maxEntries,
      maxDuration: maxDuration,
    );
    try {
      if (maxResults <= 0 || await _pathContainsSymbolicLink(basePath)) {
        return results;
      }
      await _searchRecursive(
        Directory(basePath),
        query.trim().toLowerCase(),
        results,
        0,
        showHidden: showHidden,
        maxResults: maxResults,
        token: token,
        budget: budget,
      );
    } catch (e) {
      debugPrint('Error searching: $e');
    }
    return results;
  }

  static Future<void> _searchRecursive(
    Directory dir,
    String query,
    List<FileItem> results,
    int depth, {
    bool showHidden = false,
    int maxResults = 1000,
    FileOperationToken? token,
    required FileScanBudget budget,
  }) async {
    if (token?.isCancelled == true) return;
    if (depth > 16 || results.length >= maxResults) {
      if (depth > 16) budget.truncated = true;
      return;
    }
    if (!budget.enterDirectory(token)) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (token?.isCancelled == true) return;
        if (results.length >= maxResults) break;
        if (!budget.visitEntry(token)) return;
        final rawName = p.basename(entity.path);
        if (!showHidden && rawName.startsWith('.')) continue;
        if (entity is! File && entity is! Directory) continue;
        final name = rawName.toLowerCase();
        if (query.isEmpty || name.contains(query)) {
          final item = await _readEntityAsync(entity, showHidden: showHidden);
          if (item != null && token?.isCancelled != true) results.add(item);
        }
        if (entity is Directory &&
            !_isSkippedScanDirectory(rawName) &&
            await FileSystemEntity.type(entity.path, followLinks: false) ==
                FileSystemEntityType.directory) {
          await _searchRecursive(
            entity,
            query,
            results,
            depth + 1,
            showHidden: showHidden,
            maxResults: maxResults,
            token: token,
            budget: budget,
          );
        }
      }
    } catch (e) {
      debugPrint('Files: unable to search ${dir.path}: $e');
    }
  }

  static bool _isSkippedScanDirectory(String name) {
    switch (name.toLowerCase()) {
      case 'android':
      case 'data':
      case 'obb':
      case 'cache':
      case '.thumbnails':
      case 'thumbnails':
      case 'proc':
        return true;
      default:
        return false;
    }
  }
}

class _LimitedOutputStream extends OutputStream {
  final OutputFileStream _delegate;
  final int maxLength;
  int _length = 0;

  _LimitedOutputStream(String path, {required this.maxLength})
    : _delegate = OutputFileStream(path),
      super(byteOrder: ByteOrder.littleEndian);

  void _checkLength(int count) {
    if (count < 0 || _length > maxLength - count) {
      throw const FormatException('Archive exceeds the decompression limit');
    }
  }

  @override
  int get length => _length;

  @override
  bool get isOpen => _delegate.isOpen;

  @override
  void clear() => _delegate.closeSync();

  @override
  void flush() => _delegate.flush();

  @override
  void writeByte(int value) {
    _checkLength(1);
    _delegate.writeByte(value);
    _length++;
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    final count = length ?? bytes.length;
    _checkLength(count);
    _delegate.writeBytes(bytes, length: count);
    _length += count;
  }

  @override
  void writeStream(InputStream stream) {
    final count = stream.length;
    _checkLength(count);
    _delegate.writeStream(stream);
    _length += count;
  }

  @override
  Uint8List subset(int start, [int? end]) => _delegate.subset(start, end);

  @override
  Future<void> close() => _delegate.close();

  @override
  void closeSync() => _delegate.closeSync();
}

class _ArchiveWriteBudget {
  final int maxEntrySize;
  final int maxTotalSize;
  final int maxEntries;
  int totalSize = 0;
  int entries = 0;

  _ArchiveWriteBudget({
    required this.maxEntrySize,
    required this.maxTotalSize,
    required this.maxEntries,
  });

  void addEntry() {
    entries++;
    if (entries > maxEntries) {
      throw const FormatException('Archive contains too many entries');
    }
  }

  void addFile(int size) {
    addEntry();
    if (size < 0 || size > maxEntrySize || totalSize > maxTotalSize - size) {
      throw const FormatException('Archive exceeds size limits');
    }
    totalSize += size;
  }
}

class StorageLocation {
  final String path;
  final String name;
  final bool isPrimary;

  const StorageLocation({
    required this.path,
    required this.name,
    required this.isPrimary,
  });
}
