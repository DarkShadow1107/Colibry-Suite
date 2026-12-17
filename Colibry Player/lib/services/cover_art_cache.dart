import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Bounded LRU cache for cover art thumbnails. Re-decoding JPEG/PNG from disk
/// for every visible track is the single biggest frame-time cost in the
/// library UI; caching the decoded bytes here keeps scrolling smooth on
/// large libraries.
class CoverArtCache {
  CoverArtCache({this.maxEntries = 256, this.maxBytes = 96 * 1024 * 1024});

  final int maxEntries;
  final int maxBytes;

  final LinkedHashMap<String, Uint8List> _cache =
      LinkedHashMap<String, Uint8List>();
  final Map<String, Future<Uint8List?>> _inflight =
      <String, Future<Uint8List?>>{};
  int _bytes = 0;
  final Map<String, Object> _loadTokens = {};

  int get length => _cache.length;
  int get sizeBytes => _bytes;

  Uint8List? get(String key) {
    final v = _cache.remove(key);
    if (v == null) return null;
    _cache[key] = v; // bump to most-recent
    return v;
  }

  void put(String key, Uint8List bytes) {
    if (key.isEmpty || bytes.isEmpty || bytes.length > maxBytes) return;
    final existing = _cache.remove(key);
    if (existing != null) {
      _bytes -= existing.length;
    }
    _cache[key] = bytes;
    _bytes += bytes.length;
    _evict();
  }

  void invalidate(String key) {
    _loadTokens.remove(key);
    _inflight.remove(key);
    final v = _cache.remove(key);
    if (v != null) {
      _bytes -= v.length;
    }
  }

  void clear() {
    _cache.clear();
    _inflight.clear();
    _loadTokens.clear();
    _bytes = 0;
  }

  void _evict() {
    while ((_cache.length > maxEntries || _bytes > maxBytes) &&
        _cache.isNotEmpty) {
      final firstKey = _cache.keys.first;
      final firstVal = _cache.remove(firstKey);
      if (firstVal != null) _bytes -= firstVal.length;
    }
  }

  /// Pre-load a cover from disk into the cache. Cheap when the file is
  /// already cached.
  Future<Uint8List?> primeFromFile(String filePath) async {
    final cached = get(filePath);
    if (cached != null) return cached;
    final pending = _inflight[filePath];
    if (pending != null) return pending;
    final token = Object();
    _loadTokens[filePath] = token;
    final future = _prime(filePath, token);
    _inflight[filePath] = future;
    return future;
  }

  Future<Uint8List?> _prime(String filePath, Object token) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final length = await file.length();
      if (length <= 0 || length > maxBytes) return null;
      final bytes = await file.readAsBytes();
      if (bytes.length > maxBytes) return null;
      if (!identical(_loadTokens[filePath], token)) return null;
      put(filePath, bytes);
      return bytes;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CoverArtCache.primeFromFile: $e');
      }
      return null;
    } finally {
      if (identical(_loadTokens[filePath], token)) {
        _loadTokens.remove(filePath);
        _inflight.remove(filePath);
      }
    }
  }
}
