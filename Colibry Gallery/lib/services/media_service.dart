import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';

import '../models/album.dart';
import '../models/media_item.dart';
import 'gallery_database.dart';
import 'native_media_service.dart';
import 'settings_service.dart';
import 'thumbnail_cache.dart';
import 'original_bytes_cache.dart';
import 'image_preview_service.dart';

/// Public summary of how much space the library takes, returned by
/// [MediaService.getStorageStats].
class StorageStats {
  final int imageBytes;
  final int videoBytes;
  final int totalBytes;
  final int imageCount;
  final int videoCount;
  final int totalCount;

  const StorageStats({
    required this.imageBytes,
    required this.videoBytes,
    required this.totalBytes,
    required this.imageCount,
    required this.videoCount,
    required this.totalCount,
  });

  String get formattedImages => _formatSize(imageBytes);
  String get formattedVideos => _formatSize(videoBytes);
  String get formattedTotal => _formatSize(totalBytes);
  String get formattedImageCount => _formatCount(imageCount);
  String get formattedVideoCount => _formatCount(videoCount);
  String get formattedTotalCount => _formatCount(totalCount);

  static String _formatSize(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}

class MediaDeletionResult {
  const MediaDeletionResult({
    required this.id,
    required this.success,
    this.alreadyMissing = false,
    this.error,
  });

  final String id;
  final bool success;
  final bool alreadyMissing;
  final String? error;
}

class MediaDeletionSummary {
  const MediaDeletionSummary(this.results);

  final List<MediaDeletionResult> results;

  List<String> get succeededIds => results
      .where((result) => result.success)
      .map((result) => result.id)
      .toList(growable: false);

  List<MediaDeletionResult> get failures =>
      results.where((result) => !result.success).toList(growable: false);

  bool get allSucceeded => failures.isEmpty;
}

/// Result of a direct on-disk enumeration of the well-known media roots.
/// Returned by [MediaService.scanDisk] (exposed via [MediaService.runDiagnostics])
/// and used internally by the gallery to recover files that the MediaStore
/// doesn't surface (e.g. when the OEM's indexer is broken or when the user
/// has MANAGE_EXTERNAL_STORAGE but the system refused to index a folder).
class DiskScanResult {
  final List<MediaItem> items;
  final int dirsScanned;
  final int filesScanned;
  final bool skipped;
  final String? skipReason;
  final bool truncated;

  const DiskScanResult({
    required this.items,
    required this.dirsScanned,
    required this.filesScanned,
    this.skipped = false,
    this.skipReason,
    this.truncated = false,
  });
}

class MediaService {
  static const int maxOriginalBytes = 64 * 1024 * 1024;
  static const int maxThumbnailBytes = 4 * 1024 * 1024;
  static const int maxNativeMediaItems = 100000;

  final SettingsService _settingsService;
  Set<String> _favoriteIds = {};
  bool _favoritesLoaded = false;

  /// True when the user has granted MANAGE_EXTERNAL_STORAGE in the system
  /// settings. When true, [getAllMedia] also enumerates the DCIM/Camera
  /// folders directly so photos taken by the camera app show up reliably,
  /// even on phones that keep them out of the MediaStore "all" bucket.
  bool _fullStorageAccess = false;
  int _androidSdk = 0;
  bool get supportsTrash => Platform.isAndroid && _androidSdk >= 30;
  bool _lastScanTruncated = false;
  int _cacheGeneration = 0;

  /// In-memory cache of [AssetEntity] objects indexed by asset id.  Populated
  /// during the initial [getAllMedia] scan and used by [getThumbnail] to avoid
  /// the expensive `AssetEntity.fromId()` call on every thumbnail load.
  static const int _maxCachedEntities = 2048;
  final LinkedHashMap<String, AssetEntity> _entityCache =
      LinkedHashMap<String, AssetEntity>();
  Future<void> _cacheWriteTail = Future<void>.value();

  MediaService(this._settingsService);

  bool get lastScanTruncated => _lastScanTruncated;

  /// Merges a primary source (MediaStore/photo_manager) with disk recovery
  /// results. IDs remain stable for deletion, while a matching normalized path
  /// prevents the same file from appearing twice under different IDs.
  static List<MediaItem> mergeMediaItems(
    Iterable<MediaItem> primary,
    Iterable<MediaItem> secondary,
  ) {
    final result = <MediaItem>[];
    final byId = <String, int>{};
    final byPath = <String, int>{};

    String pathKey(MediaItem item) {
      if (item.path.isEmpty) return '';
      final normalized = p.normalize(item.path).replaceAll('\\', '/');
      return Platform.isWindows ? normalized.toLowerCase() : normalized;
    }

    void add(MediaItem item) {
      final path = pathKey(item);
      final existingIndex =
          byId[item.id] ?? (path.isEmpty ? null : byPath[path]);
      if (existingIndex != null) {
        final existing = result[existingIndex];
        if (existing.size == 0 && item.size > 0) {
          result[existingIndex] = existing.copyWith(
            size: item.size,
            path: existing.path.isEmpty ? item.path : existing.path,
          );
        }
        return;
      }
      final index = result.length;
      result.add(item);
      byId[item.id] = index;
      if (path.isNotEmpty) byPath[path] = index;
    }

    for (final item in primary) {
      add(item);
    }
    for (final item in secondary) {
      add(item);
    }
    return result;
  }

  // === Permissions ===

  /// Requests the photo/video library permission (and on Android 11+ the
  /// MANAGE_EXTERNAL_STORAGE permission when the user has explicitly asked
  /// for "full storage access" from settings).
  Future<bool> requestPermissions({bool fullAccess = false}) async {
    try {
      // Always start with the media library permission. This is what
      // photo_manager uses under the hood.
      final result = await PhotoManager.requestPermissionExtend();
      final granted =
          result.isAuth ||
          result == PermissionState.authorized ||
          result == PermissionState.limited;
      if (granted) {
        await _settingsService.setPermissionGranted(true);
      }

      // Optionally escalate to MANAGE_EXTERNAL_STORAGE so we can also see
      // every DCIM/Camera file regardless of what the manufacturer did to
      // the MediaStore. On Android 11+ this requires a special intent into
      // the system settings.
      if (fullAccess) {
        await _ensureAndroidSdk();
        if (_androidSdk >= 30) {
          final manage = await Permission.manageExternalStorage.request();
          _fullStorageAccess = manage.isGranted;
        } else {
          // On older Android the READ_EXTERNAL_STORAGE permission granted
          // above is enough.
          _fullStorageAccess = true;
        }
      } else {
        _fullStorageAccess = false;
      }
      await _settingsService.setFullStorageAccess(_fullStorageAccess);

      return granted;
    } catch (e) {
      debugPrint('Permission request error: $e');
      return false;
    }
  }

  /// Returns the current permission state.  Tries the native channel
  /// first (fast, no dialog), falls back to photo_manager.
  Future<bool> hasPermission() async {
    try {
      final native = await NativeMediaService.hasPermission();
      if (native) {
        await _settingsService.setPermissionGranted(true);
        _fullStorageAccess = await _settingsService.getFullStorageAccess();
        return true;
      }
    } catch (_) {
      // Native channel not available — fall through to photo_manager.
    }
    try {
      final result = await PhotoManager.requestPermissionExtend();
      final granted =
          result.isAuth ||
          result == PermissionState.authorized ||
          result == PermissionState.limited;
      await _settingsService.setPermissionGranted(granted);
      _fullStorageAccess = await _settingsService.getFullStorageAccess();
      return granted;
    } catch (e) {
      debugPrint('Permission check error: $e');
      return false;
    }
  }

  /// Public alias of the internal disk scan.  Exposed so the diagnostics
  /// dialog can show the user exactly what was found on raw disk and so the
  /// empty state can offer a "show me what was found on disk" action.
  Future<DiskScanResult> scanDisk() => _scanDiskCameraFolder();

  /// Diagnostic helper: returns a multi-line string describing what the app
  /// can see.  Used by the "Run diagnostics" button in the empty state to
  /// give the user concrete feedback on what's happening (e.g. "the system
  /// reports permission as denied", or "we found 0 paths in the MediaStore").
  Future<String> runDiagnostics() async {
    final buf = StringBuffer();
    try {
      buf.writeln('SDK: $_androidSdk');
      buf.writeln('Full storage access: $_fullStorageAccess');
      buf.writeln('');
      final perm = await PhotoManager.requestPermissionExtend();
      buf.writeln('PhotoManager permission: ${perm.name}');
      buf.writeln('  isAuth: ${perm.isAuth}');
      buf.writeln('  hasAccess: ${perm.hasAccess}');
      buf.writeln('');

      for (final t in [
        ('common', RequestType.common),
        ('image', RequestType.image),
        ('video', RequestType.video),
      ]) {
        final paths = await PhotoManager.getAssetPathList(
          type: t.$2,
          onlyAll: true,
        );
        buf.writeln('--- type=${t.$1} ---');
        buf.writeln('onlyAll=true: ${paths.length} path(s)');
        for (final p in paths.take(5)) {
          final count = await p.assetCountAsync;
          buf.writeln('  - ${p.name} (isAll=${p.isAll}) assetCount=$count');
        }
        buf.writeln('');

        final allPaths = await PhotoManager.getAssetPathList(
          type: t.$2,
          hasAll: true,
        );
        buf.writeln('hasAll=true: ${allPaths.length} path(s)');
        for (final p in allPaths.take(10)) {
          final count = await p.assetCountAsync;
          buf.writeln('  - ${p.name} assetCount=$count');
        }
        buf.writeln('');
      }

      // Disk scan comparison — this is the most important section.  If the
      // disk scan finds more files than MediaStore reports, the user has
      // real photos that the system indexer isn't surfacing.
      buf.writeln('--- raw disk scan ---');
      final disk = await _scanDiskCameraFolder();
      if (disk.skipped) {
        buf.writeln('SKIPPED: ${disk.skipReason}');
      } else {
        buf.writeln('dirsScanned: ${disk.dirsScanned}');
        buf.writeln('filesScanned: ${disk.filesScanned}');
        buf.writeln('itemsFound: ${disk.items.length}');
        buf.writeln('truncated: ${disk.truncated}');
        buf.writeln('');
        // Group by extension for a quick visual check.
        final byExt = <String, int>{};
        for (final item in disk.items) {
          byExt[item.extension] = (byExt[item.extension] ?? 0) + 1;
        }
        for (final e in byExt.entries) {
          buf.writeln('  .${e.key}: ${e.value}');
        }
        buf.writeln('');
        // Group by top-level directory for an at-a-glance "where are my files"
        // overview.
        final byDir = <String, int>{};
        for (final item in disk.items) {
          // First two path components under /storage/emulated/0/
          final parts = item.path.split('/');
          // 0='' 1='storage' 2='emulated' 3='0' 4=<root> 5=<sub> ...
          if (parts.length >= 5) {
            final key = parts.length >= 6
                ? '/${parts[4]}/${parts[5]}/'
                : '/${parts[4]}/';
            byDir[key] = (byDir[key] ?? 0) + 1;
          }
        }
        for (final d in byDir.entries) {
          buf.writeln('  $d: ${d.value} files');
        }
      }
    } catch (e, st) {
      buf.writeln('Error: $e');
      buf.writeln(st.toString());
    }
    return buf.toString();
  }

  /// True if the app has been granted "All files access" on Android 11+,
  /// otherwise false. Used to gate the camera-folder bypass below.
  bool get hasFullStorageAccess => _fullStorageAccess;

  Future<void> _ensureAndroidSdk() async {
    if (_androidSdk != 0) return;
    if (!Platform.isAndroid) return;
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      _androidSdk = info.version.sdkInt;
    } catch (_) {
      _androidSdk = 0;
    }
  }

  Future<void> bootstrap() async {
    await _ensureAndroidSdk();
    _fullStorageAccess = await _settingsService.getFullStorageAccess();
  }

  /// Deletes stale temporary files created for video playback and sharing
  /// (prefixed `zenith_video_` / `zenith_share_`). These are regenerated on
  /// demand, so anything older than [maxAge] is safe to remove.
  Future<void> cleanupTempFiles({
    Duration maxAge = const Duration(hours: 1),
  }) async {
    try {
      final dir = Directory.systemTemp;
      if (!await dir.exists()) return;
      final now = DateTime.now();
      final ageLimit = maxAge < Duration.zero ? Duration.zero : maxAge;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name.startsWith('zenith_video_') ||
            name.startsWith('zenith_share_')) {
          try {
            final stat = await entity.stat();
            if (now.difference(stat.modified) > ageLimit) {
              await entity.delete();
            }
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // === Favorites ===

  Future<void> _loadFavoritesIfNeeded() async {
    if (_favoritesLoaded) return;
    try {
      _favoriteIds = (await GalleryDatabase.instance.getFavorites()).toSet();
      _favoritesLoaded = true;
    } catch (e) {
      debugPrint('Error loading favorites: $e');
    }
  }

  Future<void> refreshFavorites() async {
    _favoritesLoaded = false;
    await _loadFavoritesIfNeeded();
  }

  // === Persistent cache ===

  static const String _cacheFileName = 'zenith_media_cache.json';
  static const String _cacheMetaFileName = 'zenith_media_cache.meta';
  static const String _albumCacheFileName = 'zenith_album_cache.json';
  static const int _maxCacheFileBytes = 64 * 1024 * 1024;
  static const int _maxCachedItems = 100000;
  static const int _maxCachedAlbums = 10000;

  // Keep the media snapshot beside the SQLite database instead of the OS
  // temporary directory. Android is free to wipe temp/cache files at any
  // time, which made every cold launch look like a first launch.
  String get _legacyCacheDir => '${Directory.systemTemp.path}/zenith_cache';

  Future<Directory> _cacheDirectory() async {
    final databasesPath = await getDatabasesPath();
    return Directory(p.join(databasesPath, 'zenith_gallery_cache'));
  }

  Future<File> _cacheFile(String name) async {
    final directory = await _cacheDirectory();
    return File(p.join(directory.path, name));
  }

  Future<void> saveMediaCache(List<MediaItem> items) async {
    try {
      final generation = _cacheGeneration;
      final data = items.map((e) => e.toMap()).toList(growable: false);
      final encodedItems = jsonEncode(data);
      if (encodedItems.length > _maxCacheFileBytes) return;
      final savedAt = DateTime.now().millisecondsSinceEpoch;
      final cache = jsonEncode({
        'version': 1,
        'checksum': _cacheChecksum(encodedItems),
        'savedAt': savedAt,
        'items': data,
      });
      await _enqueueCacheWrite(() async {
        if (generation != _cacheGeneration) return;
        final directory = await _cacheDirectory();
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
        await _writeAtomic(File(p.join(directory.path, _cacheFileName)), cache);
        await _writeAtomic(
          File(p.join(directory.path, _cacheMetaFileName)),
          savedAt.toString(),
        );
      });
    } catch (e) {
      debugPrint('MediaService: cache write failed: $e');
    }
  }

  Future<List<MediaItem>?> loadMediaCache() async {
    final generation = _cacheGeneration;
    try {
      var file = await _cacheFile(_cacheFileName);
      if (!await file.exists()) {
        // Read the old snapshot once so upgrading does not force an
        // unnecessary scan. The next successful save migrates it.
        file = File(p.join(_legacyCacheDir, _cacheFileName));
      }
      if (!await file.exists()) return null;
      if (await file.length() > _maxCacheFileBytes) return null;
      final decoded = jsonDecode(await file.readAsString());
      List<dynamic>? rawItems;
      if (decoded is Map &&
          decoded['version'] == 1 &&
          decoded['items'] is List) {
        final items = decoded['items'] as List<dynamic>;
        final encodedItems = jsonEncode(items);
        if (decoded['checksum'] != _cacheChecksum(encodedItems)) return null;
        rawItems = items;
      } else if (decoded is List) {
        // Migrate the older list format after the next successful scan.
        rawItems = decoded;
      }
      if (rawItems == null) return null;
      if (generation != _cacheGeneration) return null;
      return rawItems
          .take(_maxCachedItems)
          .whereType<Map>()
          .where(
            (entry) =>
                entry['id'] is String && (entry['id'] as String).isNotEmpty,
          )
          .map((entry) => MediaItem.fromMap(Map<String, dynamic>.from(entry)))
          .toList();
    } catch (e) {
      debugPrint('MediaService: cache load failed: $e');
      return null;
    }
  }

  Future<bool> isMediaCacheFresh({
    Duration maxAge = const Duration(minutes: 20),
  }) async {
    try {
      final cacheFile = await _cacheFile(_cacheFileName);
      final metaFile = await _cacheFile(_cacheMetaFileName);
      int? milliseconds;
      if (await cacheFile.exists()) {
        if (await cacheFile.length() > _maxCacheFileBytes) return false;
        final decoded = jsonDecode(await cacheFile.readAsString());
        milliseconds = decoded is Map
            ? (decoded['savedAt'] as num?)?.toInt()
            : null;
      }
      if (milliseconds == null && await metaFile.exists()) {
        milliseconds = int.tryParse((await metaFile.readAsString()).trim());
      }
      if (milliseconds == null) return false;
      final age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(milliseconds),
      );
      return !age.isNegative && age <= maxAge;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveAlbumCache(List<Album> albums) async {
    try {
      final generation = _cacheGeneration;
      final data = albums.map((album) => album.toMap()).toList(growable: false);
      final encoded = jsonEncode(data);
      if (encoded.length > _maxCacheFileBytes) return;
      await _enqueueCacheWrite(() async {
        if (generation != _cacheGeneration) return;
        final directory = await _cacheDirectory();
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
        await _writeAtomic(
          File(p.join(directory.path, _albumCacheFileName)),
          jsonEncode({
            'version': 1,
            'checksum': _cacheChecksum(encoded),
            'items': data,
          }),
        );
      });
    } catch (e) {
      debugPrint('MediaService: album cache write failed: $e');
    }
  }

  Future<List<Album>?> loadAlbumCache() async {
    final generation = _cacheGeneration;
    try {
      final file = await _cacheFile(_albumCacheFileName);
      if (!await file.exists()) return null;
      if (await file.length() > _maxCacheFileBytes) return null;
      final decoded = jsonDecode(await file.readAsString());
      List<dynamic>? rawAlbums;
      if (decoded is Map &&
          decoded['version'] == 1 &&
          decoded['items'] is List) {
        final albums = decoded['items'] as List<dynamic>;
        if (decoded['checksum'] != _cacheChecksum(jsonEncode(albums))) {
          return null;
        }
        rawAlbums = albums;
      } else if (decoded is List) {
        rawAlbums = decoded;
      }
      if (rawAlbums == null) return null;
      if (generation != _cacheGeneration) return null;
      return rawAlbums
          .take(_maxCachedAlbums)
          .whereType<Map>()
          .map((entry) => Album.fromMap(Map<String, dynamic>.from(entry)))
          .toList();
    } catch (e) {
      debugPrint('MediaService: album cache load failed: $e');
      return null;
    }
  }

  Future<void> clearMediaCache() async {
    _cacheGeneration++;
    ThumbnailCache.instance.clear();
    OriginalBytesCache.instance.clear();
    _entityCache.clear();
    final names = [_cacheFileName, _cacheMetaFileName, _albumCacheFileName];
    try {
      await _enqueueCacheWrite(() async {
        try {
          final directory = await _cacheDirectory();
          for (final name in names) {
            final file = File(p.join(directory.path, name));
            if (await file.exists()) await file.delete();
          }
        } catch (_) {}
        try {
          // Also remove the previous temp snapshot after a deliberate rescan.
          for (final name in names) {
            final file = File(p.join(_legacyCacheDir, name));
            if (await file.exists()) await file.delete();
          }
        } catch (_) {}
      });
    } catch (_) {}
  }

  Future<void> _enqueueCacheWrite(Future<void> Function() operation) {
    final result = _cacheWriteTail.then((_) => operation());
    _cacheWriteTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('MediaService cache queue failed: $error\n$stack');
      },
    );
    return result;
  }

  String _cacheChecksum(String value) {
    // A small deterministic checksum catches truncated or mixed-generation
    // JSON snapshots without adding a crypto dependency to this cache.
    var hash = 2166136261;
    for (final codeUnit in value.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 16777619) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  Future<void> _writeAtomic(File target, String contents) async {
    final temporary = File(
      '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temporary.writeAsString(contents, flush: true);
      try {
        await temporary.rename(target.path);
      } catch (_) {
        // Windows and a few provider-backed filesystems reject rename-over-
        // existing. The fallback still ensures the target is never written
        // incrementally; the old snapshot remains intact until this point.
        if (await target.exists()) await target.delete();
        await temporary.rename(target.path);
      }
    } finally {
      if (await temporary.exists()) {
        try {
          await temporary.delete();
        } catch (_) {}
      }
    }
  }

  /// Loads the cached media list and schedules a background refresh of the
  /// full library.  Returns the cached list immediately so the UI renders
  /// instantly; the [onRefresh] callback is called with the fresh list once
  /// the background scan completes.
  Future<List<MediaItem>?> loadCachedWithRefresh({
    required void Function(List<MediaItem> fresh) onRefresh,
  }) async {
    final cached = await loadMediaCache();
    // Always fire a background refresh so we pick up new / deleted items.
    _refreshInBackground(onRefresh);
    return cached;
  }

  Future<void> _refreshInBackground(
    void Function(List<MediaItem>) onRefresh,
  ) async {
    try {
      final fresh = await getAllMedia();
      await saveMediaCache(fresh);
      onRefresh(fresh);
    } catch (e) {
      debugPrint('MediaService: background refresh failed: $e');
    }
  }

  // === Media enumeration ===

  /// Primary media loader.  Tries the native Kotlin MediaStore query first
  /// (fast, reliable, uses the OS's own thumbnail cache), then falls back
  /// to the [getAllMediaLegacy] (photo_manager) path if the native channel
  /// is unavailable or returns 0 items.
  ///
  /// The native path queries `MediaStore.Images.Media` and
  /// `MediaStore.Video.Media` separately and merges the results — this
  /// bypasses the broken "all" bucket that some OEMs ship.
  Future<List<MediaItem>> getAllMedia({int pageSize = 200}) async {
    pageSize = pageSize.clamp(1, 1000).toInt();
    _lastScanTruncated = false;
    // 1. Try native first.
    try {
      final native = await NativeMediaService.getAllMedia();
      if (native.isNotEmpty) {
        debugPrint(
          'MediaService: native channel returned ${native.length} items',
        );
        final nativeItems = native.map(_nativeMapToMediaItem).toList();
        final disk = await _scanDiskCameraFolder();
        _lastScanTruncated =
            native.length >= maxNativeMediaItems || disk.truncated;
        final items = mergeMediaItems(nativeItems, disk.items);
        items.sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
        return _markFavorites(items);
      }
      debugPrint(
        'MediaService: native channel returned 0 items, '
        'falling back to photo_manager',
      );
    } catch (e) {
      debugPrint(
        'MediaService: native channel error: $e, '
        'falling back to photo_manager',
      );
    }

    // 2. Fall back to the legacy photo_manager path.
    return getAllMediaLegacy(pageSize: pageSize);
  }

  Future<List<MediaItem>> _markFavorites(List<MediaItem> items) async {
    await _loadFavoritesIfNeeded();
    return items
        .map(
          (item) => item.copyWith(isFavorite: _favoriteIds.contains(item.id)),
        )
        .toList(growable: false);
  }

  /// Converts a raw map from the native Kotlin method channel into a
  /// [MediaItem].
  MediaItem _nativeMapToMediaItem(Map<String, dynamic> m) {
    final isVideo = m['isVideo'] as bool? ?? false;
    final mime = m['mimeType'] as String? ?? '';
    final relPath = m['relativePath'] as String? ?? '';
    final name = m['name'] as String? ?? 'Unknown';
    final rawId = m['id']?.toString() ?? '';
    final id = rawId.startsWith('image:') || rawId.startsWith('video:')
        ? rawId
        : '${isVideo ? 'video' : 'image'}:$rawId';

    MediaType type;
    if (isVideo) {
      type = MediaType.video;
    } else if (mime.toLowerCase().contains('gif')) {
      type = MediaType.gif;
    } else {
      type = MediaType.image;
    }

    // Album id derived from the relative path (e.g. "DCIM/Camera/" → "camera").
    String albumId;
    final lowerRel = relPath.toLowerCase();
    if (lowerRel.contains('dcim') || lowerRel.contains('camera')) {
      albumId = 'camera';
    } else if (lowerRel.contains('whatsapp')) {
      albumId = 'whatsapp';
    } else if (lowerRel.contains('screenshot')) {
      albumId = 'screenshots';
    } else if (lowerRel.contains('download')) {
      albumId = 'downloads';
    } else if (relPath.isNotEmpty) {
      albumId = relPath.replaceAll('/', '_');
    } else {
      albumId = '';
    }

    return MediaItem(
      id: id,
      path: m['path'] as String? ?? '',
      name: name,
      type: type,
      mimeType: mime,
      size: (m['size'] as num?)?.toInt() ?? 0,
      width: (m['width'] as num?)?.toInt() ?? 0,
      height: (m['height'] as num?)?.toInt() ?? 0,
      duration: (m['duration'] as num?)?.toInt() ?? 0,
      modifiedDate: DateTime.fromMillisecondsSinceEpoch(
        (m['dateModified'] as num?)?.toInt() ?? 0,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (m['dateAdded'] as num?)?.toInt() ?? 0,
      ),
      isFavorite: false,
      isHidden: false,
      albumId: albumId,
    );
  }

  /// Legacy media loader using the `photo_manager` package.  Used as a
  /// fallback when the native Kotlin channel is unavailable (e.g. on
  /// desktop or if the method channel registration failed).
  ///
  /// On Android 10+ scoped storage some manufacturers hide Camera shots
  /// from the "all" bucket, so we also pull the Camera path explicitly
  /// and de-duplicate by asset id. If neither the "all" bucket nor the
  /// Camera path produces any items we fall back to enumerating every
  /// album returned by the system.
  ///
  /// When [hasFullStorageAccess] is true we additionally try to read the
  /// DCIM/Camera folder directly from disk so images taken with the system
  /// camera always show up.
  Future<List<MediaItem>> getAllMediaLegacy({int pageSize = 200}) async {
    pageSize = pageSize.clamp(1, 1000).toInt();
    _lastScanTruncated = false;
    try {
      await _loadFavoritesIfNeeded();
      final all = <MediaItem>[];
      final seen = <String>{};

      Future<void> drainPath(AssetPathEntity path) async {
        int page = 0;
        while (true) {
          final items = await path.getAssetListPaged(
            page: page,
            size: pageSize,
          );
          if (items.isEmpty) break;
          final unseen = items.where((a) => seen.add(a.id)).toList();
          if (unseen.isNotEmpty) {
            all.addAll(await _convertAssets(unseen));
          }
          if (items.length < pageSize) break;
          page++;
        }
      }

      // 1. "All" bucket from MediaStore / gallery.
      final allBucket = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        onlyAll: true,
      );
      if (allBucket.isNotEmpty) {
        debugPrint(
          'MediaService: draining "all" bucket '
          '"${allBucket.first.name}" (${allBucket.first.id})',
        );
        await drainPath(allBucket.first);
      } else {
        debugPrint('MediaService: no "all" bucket returned by photo_manager');
      }

      // 2. Dedicated Camera path.
      final cameraPath = await _findCameraPath();
      if (cameraPath != null) {
        debugPrint('MediaService: draining camera path "${cameraPath.name}"');
        await drainPath(cameraPath);
      } else {
        debugPrint('MediaService: no camera path found');
      }

      // 3. Walk the disk directly.  On Android 10 with the granted
      //    READ_EXTERNAL_STORAGE permission this returns all files in the
      //    well-known media roots; on Android 11+ it requires the user to
      //    have granted MANAGE_EXTERNAL_STORAGE in Settings.  We always run
      //    it because some OEM MediaStores don't surface every photo the
      //    user has on disk.
      final diskResult = await _scanDiskCameraFolder();
      _lastScanTruncated = diskResult.truncated;
      if (diskResult.skipped) {
        debugPrint('MediaService: disk scan skipped: ${diskResult.skipReason}');
      } else {
        debugPrint(
          'MediaService: disk scan found ${diskResult.items.length} '
          'files in ${diskResult.dirsScanned} dirs (${diskResult.filesScanned} '
          'files inspected)',
        );
        for (final item in diskResult.items) {
          if (seen.add(item.id)) {
            all.add(item);
          }
        }
      }

      // 4. Final fallback: enumerate every album if we still have nothing.
      if (all.isEmpty) {
        debugPrint(
          'MediaService: nothing collected, falling back to '
          'enumerating every album',
        );
        final allPaths = await PhotoManager.getAssetPathList(
          type: RequestType.common,
          hasAll: false,
        );
        debugPrint('MediaService: fallback got ${allPaths.length} paths');
        for (final p in allPaths) {
          debugPrint('MediaService: fallback drain "${p.name}"');
          await drainPath(p);
        }
      }

      // 5. Last-resort fallback: try image-only and video-only buckets
      //    separately. Some scoped-storage setups don't expose a unified
      //    "common" bucket but DO have separate image and video paths.
      if (all.isEmpty) {
        debugPrint(
          'MediaService: still empty after fallback; trying '
          'image-only and video-only paths',
        );
        for (final t in [RequestType.image, RequestType.video]) {
          final paths = await PhotoManager.getAssetPathList(
            type: t,
            onlyAll: true,
          );
          for (final p in paths) {
            debugPrint('MediaService: draining type=$t path "${p.name}"');
            await drainPath(p);
          }
        }
      }

      final merged = mergeMediaItems(all, diskResult.items);
      merged.sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
      debugPrint('MediaService: total assets collected = ${merged.length}');
      return _markFavorites(merged);
    } catch (e, st) {
      debugPrint('Error loading all media: $e\n$st');
      return [];
    }
  }

  /// Returns the Camera album specifically. On scoped-storage devices the
  /// camera roll may not appear in the unified bucket, so callers can use
  /// this to surface it as a dedicated chip.
  Future<List<MediaItem>> getCameraRoll({int pageSize = 200}) async {
    pageSize = pageSize.clamp(1, 1000).toInt();
    _lastScanTruncated = false;
    try {
      await _loadFavoritesIfNeeded();
      final out = <MediaItem>[];
      final seen = <String>{};

      final cameraPath = await _findCameraPath();
      if (cameraPath != null) {
        int page = 0;
        while (true) {
          final items = await cameraPath.getAssetListPaged(
            page: page,
            size: pageSize,
          );
          if (items.isEmpty) break;
          final unseen = items.where((a) => seen.add(a.id)).toList();
          if (unseen.isNotEmpty) {
            out.addAll(await _convertAssets(unseen));
          }
          if (items.length < pageSize) break;
          page++;
        }
      }

      final diskResult = await _scanDiskCameraFolder();
      _lastScanTruncated = diskResult.truncated;
      if (!diskResult.skipped) {
        for (final item in diskResult.items) {
          if (seen.add(item.id)) out.add(item);
        }
      }

      final merged = mergeMediaItems(out, diskResult.items);
      merged.sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
      return _markFavorites(merged);
    } catch (e) {
      debugPrint('Error loading camera roll: $e');
      return [];
    }
  }

  /// Locates the camera folder by name. We try a bunch of variations
  /// because manufacturers are inconsistent.
  Future<AssetPathEntity?> _findCameraPath() async {
    try {
      // List all album-like paths and pick the one that smells like a camera
      // roll. Using hasAll:true returns the broadest set.
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        hasAll: true,
      );
      for (final path in paths) {
        final name = path.name.toLowerCase().trim();
        if (_isCameraName(name)) return path;
      }
    } catch (e) {
      debugPrint('Camera path lookup failed: $e');
    }
    return null;
  }

  bool _isCameraName(String name) {
    if (name.isEmpty) return false;
    // Common English + manufacturer-specific folder names, plus any name that
    // simply contains "camera" or "dcim" (works for some localised devices).
    return name == 'camera' ||
        name == 'camera roll' ||
        name == 'dcim' ||
        name == '100camera' ||
        name == '100ande' ||
        name == '100media' ||
        name == '100drogen' ||
        name == '100pana' ||
        name == '100apple' ||
        name == '100fuji' ||
        name == '100nikon' ||
        name == '100sony' ||
        name == '100olym' ||
        name == '100msc' ||
        name == '100abkl' ||
        name == '100_shotz' ||
        name.contains('camera') ||
        name.contains('dcim') ||
        name.contains('shotz') ||
        name.startsWith('100');
  }

  /// Walks well-known media directories on disk looking for image/video files.
  /// Skips hidden directories (`.thumbnails`, `.trashed`, `.trash`, `.trim`,
  /// `.cache`, `.tmp`, etc.) and any directory whose name starts with a dot
  /// so system cruft never shows up in the gallery.
  ///
  /// The scan runs on every Android launch — it doesn't require
  /// MANAGE_EXTERNAL_STORAGE because READ_EXTERNAL_STORAGE (granted by
  /// `PhotoManager.requestPermissionExtend` above) is enough to enumerate
  /// these paths on Android 10+.  MANAGE_EXTERNAL_STORAGE *is* still needed
  /// on Android 11+ for the system to actually return the files, so on
  /// 11+ this list is gated behind [hasFullStorageAccess].
  ///
  /// Returns the list of discovered [MediaItem]s and the count of directories
  /// walked, in a [DiskScanResult] so the diagnostic output can show what
  /// the raw disk actually contains vs. what MediaStore reports.
  Future<DiskScanResult> _scanDiskCameraFolder() async {
    final out = <MediaItem>[];
    int dirsScanned = 0;
    int filesScanned = 0;
    var truncated = false;
    if (!Platform.isAndroid) {
      return DiskScanResult(items: out, dirsScanned: 0, filesScanned: 0);
    }

    final exts = <String>{
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
      'bmp',
      'heic',
      'heif',
      'mp4',
      'mov',
      'mkv',
      'webm',
      'avi',
      '3gp',
    };
    // System-generated directories that never contain user media.  We keep
    // this list short so anything that LOOKS like a user folder is shown.
    final skipDirNames = <String>{
      '.thumbnails',
      '.trashed',
      '.trash',
      '.trim',
      '.tmp',
      '.picasa.orig',
    };
    const maxDirectories = 5000;
    const maxFilesInspected = 100000;
    const maxResults = 2000;
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    final visitedDirectories = <String>{};

    /// Decide whether a directory should be recursed into.  We skip hidden
    /// dirs and any directory whose name (case-insensitive) is in the
    /// "uninteresting" set — but we DON'T skip `screenshots` or
    /// `screenrecorder` anymore, because the user wants to see them in the
    /// gallery.
    bool shouldSkipDir(String name) {
      if (name.isEmpty) return true;
      if (name.startsWith('.')) return true;
      final lower = name.toLowerCase();
      return skipDirNames.contains(lower);
    }

    Future<void> scanDir(Directory dir, int depth) async {
      if (dirsScanned >= maxDirectories ||
          filesScanned >= maxFilesInspected ||
          out.length >= maxResults ||
          depth > 32) {
        truncated = true;
        return;
      }
      if (DateTime.now().isAfter(deadline)) {
        truncated = true;
        return;
      }
      dirsScanned++;
      try {
        final canonical = await dir.resolveSymbolicLinks();
        if (!visitedDirectories.add(canonical)) return;
        await for (final entity in dir.list(followLinks: false)) {
          if (dirsScanned >= maxDirectories ||
              filesScanned >= maxFilesInspected ||
              out.length >= maxResults ||
              DateTime.now().isAfter(deadline)) {
            truncated = true;
            break;
          }
          final type = await FileSystemEntity.type(
            entity.path,
            followLinks: false,
          );
          if (type == FileSystemEntityType.link) continue;
          if (type == FileSystemEntityType.directory && entity is Directory) {
            final name = entity.path.split(Platform.pathSeparator).last;
            if (shouldSkipDir(name)) continue;
            await scanDir(entity, depth + 1);
          } else if (type == FileSystemEntityType.file && entity is File) {
            filesScanned++;
            final ext = p
                .extension(entity.path)
                .toLowerCase()
                .replaceFirst('.', '');
            if (!exts.contains(ext)) continue;
            try {
              final stat = await entity.stat();
              if (out.length >= maxResults) {
                truncated = true;
                continue;
              }
              final canonicalPath = p.normalize(
                await entity.resolveSymbolicLinks(),
              );
              final id = 'disk:$canonicalPath';
              out.add(
                MediaItem(
                  id: id,
                  path: canonicalPath,
                  name: p.basename(canonicalPath),
                  type: _mediaTypeForExt(ext),
                  mimeType: _mimeForExt(ext),
                  size: stat.size,
                  width: 0,
                  height: 0,
                  duration: 0,
                  modifiedDate: stat.modified,
                  createdAt: stat.modified,
                  isFavorite: _favoriteIds.contains(id),
                  isHidden: false,
                  albumId: _albumIdFromPath(canonicalPath),
                ),
              );
            } catch (e) {
              debugPrint('MediaService: stat failed for ${entity.path}: $e');
            }
          }
        }
      } catch (e) {
        debugPrint('MediaService: scan failed for ${dir.path}: $e');
      }
    }

    // Walk every well-known media root.  On Android 11+ only run if the user
    // has explicitly granted MANAGE_EXTERNAL_STORAGE — without it the system
    // returns SecurityException for any path outside the app sandbox.
    await _ensureAndroidSdk();
    final needsManage = _androidSdk >= 30 && !_fullStorageAccess;
    if (needsManage) {
      debugPrint(
        'MediaService: skipping disk scan — Android 11+ requires '
        'MANAGE_EXTERNAL_STORAGE for /storage/emulated/0 access',
      );
      return DiskScanResult(
        items: out,
        dirsScanned: 0,
        filesScanned: 0,
        skipped: true,
        skipReason: 'Android 11+ needs Full storage access for /storage/...',
      );
    }

    final roots = <String>[
      '/storage/emulated/0/DCIM',
      '/storage/emulated/0/Pictures',
      '/storage/emulated/0/Movies',
      '/storage/emulated/0/WhatsApp/Media/WhatsApp Images',
      '/storage/emulated/0/WhatsApp/Media/WhatsApp Video',
      '/storage/emulated/0/WhatsApp/Media/WhatsApp Animated Gifs',
      '/storage/emulated/0/Telegram/Telegram Images',
      '/storage/emulated/0/Telegram/Telegram Video',
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Recordings',
      '/storage/emulated/0/Screenshots',
      '/storage/emulated/0/PhotoEditor',
      '/storage/emulated/0/Instagram',
      '/storage/emulated/0/Snapchat',
      '/storage/emulated/0/TikTok',
    ];

    for (final root in roots) {
      if (truncated) break;
      final dir = Directory(root);
      if (await dir.exists()) {
        debugPrint('MediaService: scanning disk $root');
        await scanDir(dir, 0);
      }
    }

    debugPrint(
      'MediaService: disk scan complete: '
      'files=$filesScanned dirs=$dirsScanned found=${out.length}',
    );
    return DiskScanResult(
      items: out,
      dirsScanned: dirsScanned,
      filesScanned: filesScanned,
      truncated:
          truncated ||
          dirsScanned >= maxDirectories ||
          filesScanned >= maxFilesInspected ||
          out.length >= maxResults,
    );
  }

  /// Maps a disk path to an album id used by the filter chips.
  String _albumIdFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.contains('/dcim/camera') || lower.contains('/dcim/100')) {
      return 'camera';
    }
    if (lower.contains('/whatsapp')) return 'whatsapp';
    if (lower.contains('/telegram')) return 'telegram';
    if (lower.contains('/screenshot')) return 'screenshots';
    if (lower.contains('/movie') || lower.contains('/video')) {
      return 'videos';
    }
    if (lower.contains('/picture') || lower.contains('/photo')) {
      return 'photos';
    }
    return 'other';
  }

  MediaType _mediaTypeForExt(String ext) {
    if (ext == 'mp4' ||
        ext == 'mov' ||
        ext == 'mkv' ||
        ext == 'webm' ||
        ext == 'avi' ||
        ext == '3gp') {
      return MediaType.video;
    }
    if (ext == 'gif') return MediaType.gif;
    return MediaType.image;
  }

  String _mimeForExt(String ext) {
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'bmp':
        return 'image/bmp';
      case 'heic':
      case 'heif':
        return 'image/heic';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'mkv':
        return 'video/x-matroska';
      case 'webm':
        return 'video/webm';
      case 'avi':
        return 'video/x-msvideo';
      case '3gp':
        return 'video/3gpp';
      default:
        return 'application/octet-stream';
    }
  }

  /// Streams pages of media so callers can render the first page instantly
  /// and append more items as they arrive.
  Stream<List<MediaItem>> getAllMediaStream({int pageSize = 200}) async* {
    pageSize = pageSize.clamp(1, 1000).toInt();
    _lastScanTruncated = false;
    try {
      await _loadFavoritesIfNeeded();
      final seen = <String>{};
      final seenPaths = <String>{};
      String pathKey(MediaItem item) {
        if (item.path.isEmpty) return '';
        final normalized = p.normalize(item.path).replaceAll('\\', '/');
        return Platform.isWindows ? normalized.toLowerCase() : normalized;
      }

      final List<AssetPathEntity> sources = [];

      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        onlyAll: true,
      );
      if (albums.isNotEmpty) sources.add(albums.first);
      final cameraPath = await _findCameraPath();
      if (cameraPath != null) sources.add(cameraPath);

      for (final path in sources) {
        int page = 0;
        while (true) {
          final items = await path.getAssetListPaged(
            page: page,
            size: pageSize,
          );
          if (items.isEmpty) break;
          final unique = <AssetEntity>[];
          for (final a in items) {
            if (seen.add(a.id)) unique.add(a);
          }
          if (unique.isNotEmpty) {
            final converted = await _convertAssets(unique);
            final filtered = converted
                .where((item) {
                  final key = pathKey(item);
                  return key.isEmpty || seenPaths.add(key);
                })
                .toList(growable: false);
            if (filtered.isNotEmpty) yield filtered;
          }
          if (items.length < pageSize) break;
          page++;
        }
      }

      final diskResult = await _scanDiskCameraFolder();
      _lastScanTruncated = diskResult.truncated;
      if (!diskResult.skipped) {
        final unique = <MediaItem>[];
        for (final item in diskResult.items) {
          final key = pathKey(item);
          if (seen.add(item.id) && (key.isEmpty || seenPaths.add(key))) {
            unique.add(item);
          }
        }
        if (unique.isNotEmpty) yield unique;
      }
    } catch (e) {
      debugPrint('Error streaming all media: $e');
    }
  }

  // === Albums ===

  Future<List<Album>> getAlbums() async {
    try {
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        hasAll: true,
      );

      final albums = <Album>[];
      for (final path in paths) {
        final count = await path.assetCountAsync;
        String coverPath = '';
        if (count > 0) {
          final assets = await path.getAssetListRange(start: 0, end: 1);
          if (assets.isNotEmpty) {
            coverPath = assets.first.id;
          }
        }

        albums.add(
          Album(
            id: path.id,
            name: path.name,
            coverPath: coverPath,
            mediaCount: count,
            createdAt: DateTime.now(),
            isAuto: true,
          ),
        );
      }
      return albums;
    } catch (e) {
      debugPrint('Error loading albums: $e');
      return [];
    }
  }

  Future<List<MediaItem>> getMediaByAlbum(
    String albumId, {
    int pageSize = 200,
  }) async {
    try {
      await _loadFavoritesIfNeeded();
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        hasAll: false,
      );

      for (final path in paths) {
        if (path.id == albumId) {
          final all = <MediaItem>[];
          int page = 0;
          while (true) {
            final items = await path.getAssetListPaged(
              page: page,
              size: pageSize,
            );
            if (items.isEmpty) break;
            all.addAll(await _convertAssets(items));
            if (items.length < pageSize) break;
            page++;
          }
          return all;
        }
      }
      return [];
    } catch (e) {
      debugPrint('Error loading album media: $e');
      return [];
    }
  }

  Future<List<MediaItem>> getFavorites() async {
    await _loadFavoritesIfNeeded();
    final all = await getAllMedia();
    return all.where((m) => _favoriteIds.contains(m.id)).toList();
  }

  Future<List<MediaItem>> getRecentMedia() async {
    final all = await getAllMedia();
    all.sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
    return all.take(50).toList();
  }

  Future<MediaItem?> getMediaById(String id) async {
    if (id.startsWith('disk:')) {
      // Disk-sourced media. Look it up by path.
      final path = id.substring('disk:'.length);
      final file = File(path);
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final stat = await file.stat();
      final ext = path.split('.').last.toLowerCase();
      return MediaItem(
        id: id,
        path: path,
        name: path.split(Platform.pathSeparator).last,
        type: _mediaTypeForExt(ext),
        mimeType: _mimeForExt(ext),
        size: stat.size,
        width: 0,
        height: 0,
        duration: 0,
        modifiedDate: stat.modified,
        createdAt: stat.modified,
        isFavorite: _favoriteIds.contains(id),
        isHidden: false,
        albumId: 'camera',
      );
    }
    if (id.startsWith('image:') || id.startsWith('video:')) {
      final media = await getAllMedia();
      for (final item in media) {
        if (item.id == id) return item;
      }
      return null;
    }
    final entity = await AssetEntity.fromId(id);
    if (entity == null) return null;
    return (await _convertAssets([entity])).first;
  }

  Future<void> toggleFavorite(String mediaId) async {
    await _loadFavoritesIfNeeded();
    if (_favoriteIds.contains(mediaId)) {
      _favoriteIds.remove(mediaId);
      await GalleryDatabase.instance.removeFavorite(mediaId);
    } else {
      _favoriteIds.add(mediaId);
      await GalleryDatabase.instance.addFavorite(mediaId);
    }
  }

  Future<MediaDeletionSummary> deleteMedia(Iterable<String> mediaIds) async {
    final results = <MediaDeletionResult>[];
    for (final id in mediaIds.toSet()) {
      if (id.isEmpty) continue;
      if (id.startsWith('disk:')) {
        final path = id.substring('disk:'.length);
        try {
          final file = File(path);
          final type = await FileSystemEntity.type(path, followLinks: false);
          if (type == FileSystemEntityType.notFound) {
            results.add(
              MediaDeletionResult(id: id, success: true, alreadyMissing: true),
            );
          } else if (type != FileSystemEntityType.file) {
            results.add(
              MediaDeletionResult(
                id: id,
                success: false,
                error: 'Refusing to delete a non-regular media path',
              ),
            );
          } else {
            await file.delete();
            final deleted = !await file.exists();
            results.add(
              MediaDeletionResult(
                id: id,
                success: deleted,
                error: deleted ? null : 'File still exists after deletion',
              ),
            );
          }
          final result = results.last;
          if (result.success) _invalidateCaches(id);
        } catch (e) {
          debugPrint('MediaService: failed to delete $path: $e');
          results.add(
            MediaDeletionResult(id: id, success: false, error: e.toString()),
          );
        }
        continue;
      }

      final rawId = id.startsWith('image:') || id.startsWith('video:')
          ? id.substring(id.indexOf(':') + 1)
          : id;
      try {
        // Keep each OS operation observable so a partial batch cannot be
        // mistaken for a complete deletion.
        final deletedIds = await PhotoManager.editor.deleteWithIds([rawId]);
        final deleted = deletedIds.contains(rawId);
        if (deleted) _invalidateCaches(id);
        results.add(
          MediaDeletionResult(
            id: id,
            success: deleted,
            error: deleted ? null : 'MediaStore did not confirm deletion',
          ),
        );
      } catch (e) {
        debugPrint('MediaService: failed to delete $id: $e');
        results.add(
          MediaDeletionResult(id: id, success: false, error: e.toString()),
        );
      }
    }

    final succeeded = results
        .where((result) => result.success)
        .map((result) => result.id);
    try {
      await GalleryDatabase.instance.removeMediaReferences(succeeded);
    } catch (e) {
      // The media is already gone, but retain a recoverable warning rather
      // than reporting a destructive database failure as a media failure.
      debugPrint('MediaService: failed to reconcile deleted media: $e');
    }
    return MediaDeletionSummary(List.unmodifiable(results));
  }

  Future<void> hideMedia(String mediaId) async {
    try {
      if (mediaId.startsWith('disk:')) {
        debugPrint(
          'Hide media: disk file $mediaId '
          '(platform-specific implementation)',
        );
        return;
      }
      final entity = await AssetEntity.fromId(
        mediaId.startsWith('image:') || mediaId.startsWith('video:')
            ? mediaId.substring(mediaId.indexOf(':') + 1)
            : mediaId,
      );
      if (entity != null) {
        debugPrint(
          'Hide media: ${entity.id} (platform-specific implementation)',
        );
      }
    } catch (e) {
      debugPrint('Error hiding media: $e');
    }
  }

  Future<Map<String, String>> getMediaInfo(String path) async {
    final info = <String, String>{};
    try {
      final file = File(path);
      if (await file.exists()) {
        final stat = await file.stat();
        info['filename'] = file.uri.pathSegments.last;
        info['path'] = path;
        info['size'] = '${stat.size}';
        info['modified'] = stat.modified.toIso8601String();
      }
    } catch (e) {
      debugPrint('Error getting media info: $e');
    }
    return info;
  }

  /// Returns a cached thumbnail of an asset. Resolves an [AssetEntity] for
  /// [assetId], then loads and caches the bytes at the requested [width]x[height].
  Future<Uint8List?> getThumbnail(
    String assetId, {
    int width = 256,
    int height = 256,
    int quality = 80,
  }) {
    final targetWidth = width.clamp(64, 1024).toInt();
    final targetHeight = height.clamp(64, 1024).toInt();
    final isNativeMediaId =
        assetId.startsWith('image:') || assetId.startsWith('video:');
    // Android's native thumbnail API does not accept a quality argument.
    // Treat its responses as the same cache entry across callers so a
    // prefetch can satisfy the grid instead of doing identical I/O twice.
    final targetQuality = isNativeMediaId ? 80 : quality.clamp(1, 95).toInt();
    final cache = ThumbnailCache.instance;
    final cached = cache.get(assetId, targetWidth, targetHeight, targetQuality);
    if (cached != null) return Future<Uint8List?>.value(cached);

    if (isNativeMediaId) {
      return cache.getOrLoad(
        assetId,
        targetWidth,
        targetHeight,
        targetQuality,
        () async {
          final data = await NativeMediaService.getThumbnail(
            assetId,
            isVideo: assetId.startsWith('video:'),
            width: targetWidth,
            height: targetHeight,
          );
          return data != null && data.length <= maxThumbnailBytes ? data : null;
        },
      );
    }

    final entity = _entityCache[assetId];
    if (entity != null) {
      _touchEntity(assetId, entity);
      return cache.getOrLoad(
        assetId,
        targetWidth,
        targetHeight,
        targetQuality,
        () async {
          final data = await ThumbnailCache.loadEntityThumbnail(
            entity,
            targetWidth,
            targetHeight,
            targetQuality,
          );
          return data != null && data.length <= maxThumbnailBytes ? data : null;
        },
      );
    }

    return cache.getOrLoad(
      assetId,
      targetWidth,
      targetHeight,
      targetQuality,
      () async {
        if (assetId.startsWith('disk:')) {
          final path = assetId.substring('disk:'.length);
          final file = File(path);
          if (!await file.exists()) return null;
          if (await file.length() > 16 * 1024 * 1024) return null;
          final data = await file.readAsBytes();
          final preview = await ImagePreviewService.downscaleForAnalysis(
            data,
            maxDimension: targetWidth > targetHeight
                ? targetWidth
                : targetHeight,
            quality: targetQuality,
          );
          return preview != null && preview.length <= maxThumbnailBytes
              ? preview
              : null;
        }
        final e = await AssetEntity.fromId(assetId);
        if (e == null) return null;
        _rememberEntity(e);
        final data = await ThumbnailCache.loadEntityThumbnail(
          e,
          targetWidth,
          targetHeight,
          targetQuality,
        );
        return data != null && data.length <= maxThumbnailBytes ? data : null;
      },
    );
  }

  /// Batch-loads [AssetEntity] objects for the given [ids] so they are
  /// available in [_entityCache] for subsequent thumbnail requests.
  /// Returns immediately on disk-sourced ids.
  Future<void> batchLoadEntities(Iterable<String> ids) async {
    final futures = <Future<AssetEntity?>>[];
    int count = 0;
    for (final id in ids) {
      if (id.startsWith('disk:') ||
          id.startsWith('image:') ||
          id.startsWith('video:')) {
        continue;
      }
      if (_entityCache.containsKey(id)) {
        final entity = _entityCache[id]!;
        _touchEntity(id, entity);
        continue;
      }
      futures.add(AssetEntity.fromId(id));
      count++;
      if (count >= 40) break; // limit batch size
    }
    if (futures.isEmpty) return;
    final entities = await Future.wait(futures);
    for (final e in entities) {
      if (e != null) _rememberEntity(e);
    }
  }

  /// Pre-loads thumbnails for the first [count] items in [mediaIds] so they
  /// appear instantly when the grid renders.  Uses the native thumbnail
  /// loader which hits the OS's on-disk cache.
  Future<void> preloadThumbnails(
    Iterable<String> mediaIds, {
    int width = 256,
    int height = 256,
    int quality = 60,
  }) async {
    final futures = <Future<Uint8List?>>[];
    int loaded = 0;
    for (final id in mediaIds) {
      if (id.startsWith('disk:')) continue;
      // getThumbnail handles the in-memory cache and native/legacy split.
      futures.add(
        getThumbnail(id, width: width, height: height, quality: quality),
      );
      loaded++;
      if (loaded >= 30) break;
    }
    if (futures.isNotEmpty) await Future.wait(futures);
  }

  /// Loads the full-resolution bytes for an asset (used for editing).
  /// Tries the native channel first, then falls back to photo_manager.
  Future<Uint8List?> getOriginalBytes(
    String assetId, {
    bool isVideo = false,
  }) async {
    try {
      if (assetId.startsWith('disk:')) {
        final file = File(assetId.substring('disk:'.length));
        return _readBoundedFile(file);
      }
      // Native channel — much faster than AssetEntity.originBytes.
      final native = await NativeMediaService.getFullImage(
        assetId,
        isVideo: isVideo,
      );
      if (native != null) {
        return native.length <= maxOriginalBytes ? native : null;
      }
      if (Platform.isAndroid &&
          (assetId.startsWith('image:') || assetId.startsWith('video:'))) {
        return null;
      }
      // Fallback to photo_manager.
      final entity = await AssetEntity.fromId(assetId);
      if (entity == null) return null;
      final file = await entity.file;
      if (file != null && await file.length() > maxOriginalBytes) return null;
      final bytes = await entity.originBytes;
      if (bytes == null || bytes.length > maxOriginalBytes) return null;
      return bytes;
    } catch (e) {
      debugPrint('Error loading original bytes: $e');
      return null;
    }
  }

  Future<Uint8List?> _readBoundedFile(File file) async {
    if (!await file.exists()) return null;
    final input = await file.open();
    final builder = BytesBuilder(copy: false);
    var total = 0;
    try {
      while (true) {
        final chunk = await input.read(64 * 1024);
        if (chunk.isEmpty) break;
        if (total > maxOriginalBytes - chunk.length) {
          debugPrint('MediaService: refusing oversized original ${file.path}');
          return null;
        }
        builder.add(chunk);
        total += chunk.length;
      }
      return builder.takeBytes();
    } finally {
      await input.close();
    }
  }

  /// Loads the full file for an asset (used for sharing/saving).
  ///
  /// For disk-sourced items returns the real file.  For native MediaStore
  /// items, copies the content behind the `content://` URI to a temporary
  /// file and returns that (required because Share.shareXFiles expects a
  /// real path).  Falls back to photo_manager for legacy items.
  Future<File?> getFile(String assetId, {bool isVideo = false}) async {
    try {
      if (assetId.startsWith('disk:')) {
        final f = File(assetId.substring('disk:'.length));
        return await f.exists() ? f : null;
      }
      final uriString = await NativeMediaService.getFileUri(
        assetId,
        isVideo: isVideo,
      );
      if (uriString != null) {
        final safeExt = isVideo ? '.mp4' : '.jpg';
        final tempDir = Directory.systemTemp;
        final token = assetId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
        final shortToken = token.substring(
          0,
          token.length.clamp(0, 40).toInt(),
        );
        final outFile = File(
          p.join(
            tempDir.path,
            'zenith_share_${shortToken}_${DateTime.now().microsecondsSinceEpoch}$safeExt',
          ),
        );
        final ok = await NativeMediaService.copyToTempFile(
          assetId,
          outFile.path,
          isVideo: isVideo,
        );
        if (ok && await outFile.exists() && await outFile.length() > 0) {
          return outFile;
        }
        if (await outFile.exists()) {
          try {
            await outFile.delete();
          } catch (_) {}
        }
      }
      final entity = await AssetEntity.fromId(assetId);
      return entity?.file;
    } catch (e) {
      debugPrint('Error loading file: $e');
      return null;
    }
  }

  /// Deletes only files created by [getFile]. Real library files are never
  /// eligible for this cleanup path.
  Future<void> cleanupTempFile(File file) async {
    final name = p.basename(file.path);
    if (!name.startsWith('zenith_share_') &&
        !name.startsWith('zenith_video_')) {
      return;
    }
    try {
      final tempPath = p.normalize(Directory.systemTemp.path);
      final parent = p.normalize(file.parent.path);
      if (parent != tempPath) return;
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  void _rememberEntity(AssetEntity entity) {
    _entityCache.remove(entity.id);
    _entityCache[entity.id] = entity;
    while (_entityCache.length > _maxCachedEntities) {
      _entityCache.remove(_entityCache.keys.first);
    }
  }

  void _touchEntity(String id, AssetEntity entity) {
    _entityCache.remove(id);
    _entityCache[id] = entity;
  }

  void _invalidateCaches(String id) {
    ThumbnailCache.instance.invalidate(id);
    for (final type in ['image', 'video']) {
      OriginalBytesCache.instance.invalidate('original:$id:$type');
    }
    _entityCache.remove(id);
  }

  List<MediaItem> searchMedia(List<MediaItem> allMedia, String query) {
    if (query.isEmpty) return allMedia;
    final lower = query.toLowerCase();
    return allMedia.where((m) {
      return m.name.toLowerCase().contains(lower) ||
          m.path.toLowerCase().contains(lower) ||
          m.extension.contains(lower);
    }).toList();
  }

  /// Returns total storage usage across the entire visible library. Skips
  /// any item whose size is unknown (size == 0).
  Future<StorageStats> getStorageStats(List<MediaItem> media) async {
    int imageBytes = 0;
    int videoBytes = 0;
    int imageCount = 0;
    int videoCount = 0;
    for (final m in media) {
      final s = m.size;
      if (m.type == MediaType.video) {
        videoBytes += s;
        videoCount++;
      } else {
        imageBytes += s;
        imageCount++;
      }
    }
    return StorageStats(
      imageBytes: imageBytes,
      videoBytes: videoBytes,
      totalBytes: imageBytes + videoBytes,
      imageCount: imageCount,
      videoCount: videoCount,
      totalCount: imageCount + videoCount,
    );
  }

  Future<List<MediaItem>> _convertAssets(List<AssetEntity> assets) async {
    // Cache entities for fast thumbnail loading later.
    for (final a in assets) {
      _rememberEntity(a);
    }
    return Future.wait(assets.map((a) => _convertAsset(a)));
  }

  Future<MediaItem> _convertAsset(AssetEntity asset) async {
    MediaType type;
    switch (asset.type) {
      case AssetType.video:
        type = MediaType.video;
        break;
      case AssetType.image:
        if (asset.mimeType?.toLowerCase().contains('gif') == true) {
          type = MediaType.gif;
        } else {
          type = MediaType.image;
        }
        break;
      default:
        type = MediaType.image;
    }

    // NO originFile/stat calls here — that was the main performance killer
    // (resolves a content URI → File for every single asset).  The file path
    // and size are resolved lazily on demand via getFile() / getOriginalBytes()
    // when the user actually opens or edits an item.
    //
    // Build a best-effort path from asset metadata so the grid / info screen
    // has something to show without hitting disk.
    final relPath = asset.relativePath;
    final title = asset.title;
    final path = (relPath != null && title != null && title.isNotEmpty)
        ? '/storage/emulated/0/$relPath/$title'
        : '';
    final albumId = (relPath != null)
        ? (relPath.toLowerCase().contains('dcim') ||
                  relPath.toLowerCase().contains('camera')
              ? 'camera'
              : relPath.replaceAll('/', '_'))
        : '';

    return MediaItem(
      id: asset.id,
      path: path,
      name: title ?? 'IMG_${asset.id}',
      type: type,
      mimeType: asset.mimeType ?? '',
      size: 0,
      width: asset.width,
      height: asset.height,
      duration: asset.duration,
      modifiedDate: asset.modifiedDateTime,
      createdAt: asset.createDateTime,
      isFavorite: _favoriteIds.contains(asset.id),
      isHidden: false,
      albumId: albumId,
    );
  }
}
