class CacheEntry<T> {
  final T value;
  final DateTime storedAt;
  CacheEntry(this.value) : storedAt = DateTime.now();
  bool isFresh(Duration ttl) => DateTime.now().difference(storedAt) < ttl;
}

class WeatherCache {
  static const Duration _defaultTtl = Duration(minutes: 10);

  final Map<String, CacheEntry<Map<String, dynamic>>> _forecast =
      <String, CacheEntry<Map<String, dynamic>>>{};
  final Map<String, CacheEntry<Map<String, dynamic>>> _airQuality =
      <String, CacheEntry<Map<String, dynamic>>>{};
  final Map<String, CacheEntry<List<dynamic>>> _geocoding =
      <String, CacheEntry<List<dynamic>>>{};
  final Map<String, CacheEntry<Map<String, dynamic>>> _warnings =
      <String, CacheEntry<Map<String, dynamic>>>{};

  static String _key(double lat, double lon) =>
      '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';

  Map<String, dynamic>? getForecast(double lat, double lon) {
    final entry = _forecast[_key(lat, lon)];
    if (entry == null) return null;
    if (!entry.isFresh(_defaultTtl)) {
      _forecast.remove(_key(lat, lon));
      return null;
    }
    return entry.value;
  }

  void putForecast(double lat, double lon, Map<String, dynamic> data) {
    _forecast[_key(lat, lon)] = CacheEntry(data);
  }

  Map<String, dynamic>? getAirQuality(double lat, double lon) {
    final entry = _airQuality[_key(lat, lon)];
    if (entry == null) return null;
    if (!entry.isFresh(_defaultTtl)) {
      _airQuality.remove(_key(lat, lon));
      return null;
    }
    return entry.value;
  }

  void putAirQuality(double lat, double lon, Map<String, dynamic> data) {
    _airQuality[_key(lat, lon)] = CacheEntry(data);
  }

  List<dynamic>? getGeocoding(String query) {
    final entry = _geocoding[query.toLowerCase().trim()];
    if (entry == null) return null;
    if (!entry.isFresh(const Duration(minutes: 30))) {
      _geocoding.remove(query.toLowerCase().trim());
      return null;
    }
    return entry.value;
  }

  void putGeocoding(String query, List<dynamic> results) {
    _geocoding[query.toLowerCase().trim()] = CacheEntry(results);
  }

  Map<String, dynamic>? getWarnings(double lat, double lon) {
    final entry = _warnings[_key(lat, lon)];
    if (entry == null) return null;
    // The upstream warnings endpoint is currently unavailable in some
    // regions. Keep an empty/failed result for a few hours instead of
    // retrying the same 404 on every weather refresh.
    if (!entry.isFresh(const Duration(hours: 6))) {
      _warnings.remove(_key(lat, lon));
      return null;
    }
    return entry.value;
  }

  void putWarnings(double lat, double lon, Map<String, dynamic> data) {
    _warnings[_key(lat, lon)] = CacheEntry(data);
  }

  void clear() {
    _forecast.clear();
    _airQuality.clear();
    _geocoding.clear();
    _warnings.clear();
  }
}
