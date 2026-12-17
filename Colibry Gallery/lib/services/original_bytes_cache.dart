import 'dart:collection';
import 'dart:typed_data';

/// Small in-memory LRU for original image bytes.
///
/// Browsing never uses this cache; it is shared by the viewer, editor, and
/// info screen so opening those surfaces at the same time does not read and
/// decode the same file repeatedly. Large originals are intentionally not
/// retained so a single modern phone photo cannot evict the whole process.
class OriginalBytesCache {
  OriginalBytesCache._();

  static final instance = OriginalBytesCache._();

  static const _maxBytes = 32 * 1024 * 1024;
  static const _maxEntryBytes = 16 * 1024 * 1024;

  final LinkedHashMap<String, Uint8List> _cache = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _inFlight = {};
  int _cacheBytes = 0;
  int _generation = 0;

  Future<Uint8List?> getOrLoad(
    String key,
    Future<Uint8List?> Function() loader,
  ) {
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return Future<Uint8List?>.value(cached);
    }

    final running = _inFlight[key];
    if (running != null) return running;

    final generation = _generation;
    late Future<Uint8List?> future;
    future = () async {
      try {
        final bytes = await loader();
        if (bytes != null &&
            bytes.isNotEmpty &&
            bytes.length <= _maxEntryBytes &&
            generation == _generation) {
          _insert(key, bytes);
        }
        return bytes;
      } finally {
        if (identical(_inFlight[key], future)) _inFlight.remove(key);
      }
    }();

    _inFlight[key] = future;
    return future;
  }

  void invalidate(String key) {
    _generation++;
    final bytes = _cache.remove(key);
    if (bytes != null) _cacheBytes -= bytes.length;
    _inFlight.remove(key);
  }

  void clear() {
    _generation++;
    _cache.clear();
    _inFlight.clear();
    _cacheBytes = 0;
  }

  void _insert(String key, Uint8List bytes) {
    final previous = _cache.remove(key);
    if (previous != null) _cacheBytes -= previous.length;
    _cache[key] = bytes;
    _cacheBytes += bytes.length;

    while (_cacheBytes > _maxBytes && _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final oldest = _cache.remove(oldestKey)!;
      _cacheBytes -= oldest.length;
    }
  }
}
