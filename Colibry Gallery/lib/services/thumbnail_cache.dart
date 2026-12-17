import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

/// Small in-memory thumbnail cache with an explicit byte budget.
///
/// Entry-count-only caches grow unpredictably because a thumbnail's encoded
/// size varies by camera and format. A byte budget keeps scrolling smooth
/// without allowing a large library to consume the whole heap.
class ThumbnailCache {
  ThumbnailCache._();
  static final ThumbnailCache instance = ThumbnailCache._();

  static const int _maxBytes = 48 * 1024 * 1024;

  final LinkedHashMap<String, Uint8List> _cache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, Future<Uint8List?>> _inflight =
      <String, Future<Uint8List?>>{};
  int _cacheBytes = 0;

  String _key(String id, int w, int h, int quality) => '$id|${w}x$h|$quality';

  Uint8List? get(String id, int w, int h, int quality) {
    final key = _key(id, w, h, quality);
    final value = _cache.remove(key);
    if (value != null) _cache[key] = value;
    return value;
  }

  Future<Uint8List?> getOrLoad(
    String id,
    int w,
    int h,
    int quality,
    Future<Uint8List?> Function() loader,
  ) {
    final key = _key(id, w, h, quality);
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return Future<Uint8List?>.value(cached);
    }

    final pending = _inflight[key];
    if (pending != null) return pending;

    late Future<Uint8List?> future;
    future = _runLoader(loader)
        .then((data) {
          if (data != null && identical(_inflight[key], future)) {
            _put(key, data);
          }
          return data;
        })
        .whenComplete(() {
          if (identical(_inflight[key], future)) _inflight.remove(key);
        });
    _inflight[key] = future;
    return future;
  }

  Future<Uint8List?> _runLoader(Future<Uint8List?> Function() loader) async {
    try {
      return await loader();
    } catch (e) {
      debugPrint('ThumbnailCache load error: $e');
      return null;
    }
  }

  void _put(String key, Uint8List data) {
    if (data.lengthInBytes > _maxBytes) return;

    final previous = _cache.remove(key);
    if (previous != null) _cacheBytes -= previous.lengthInBytes;
    _cache[key] = data;
    _cacheBytes += data.lengthInBytes;

    while (_cacheBytes > _maxBytes && _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final oldest = _cache.remove(oldestKey);
      if (oldest != null) _cacheBytes -= oldest.lengthInBytes;
    }
  }

  void invalidate(String id) {
    final prefix = '$id|';
    final keys = _cache.keys.where((key) => key.startsWith(prefix)).toList();
    for (final key in keys) {
      final value = _cache.remove(key);
      if (value != null) _cacheBytes -= value.lengthInBytes;
    }
    _inflight.removeWhere((key, _) => key.startsWith(prefix));
  }

  void clear() {
    _cache.clear();
    _inflight.clear();
    _cacheBytes = 0;
  }

  static Future<Uint8List?> loadEntityThumbnail(
    AssetEntity entity,
    int width,
    int height,
    int quality,
  ) async {
    try {
      return await entity.thumbnailDataWithSize(
        ThumbnailSize(width.clamp(64, 1024), height.clamp(64, 1024)),
        quality: quality.clamp(1, 100),
      );
    } catch (e) {
      debugPrint('AssetEntity thumbnail error: $e');
      return null;
    }
  }
}
