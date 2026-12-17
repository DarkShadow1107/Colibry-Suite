import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/location_data.dart';
import 'weather_cache.dart';

class OpenMeteoApiService {
  static const String _forecastBase = 'https://api.open-meteo.com/v1/forecast';
  static const String _airQualityBase =
      'https://air-quality-api.open-meteo.com/v1/air-quality';
  static const String _warningsBase =
      'https://api.open-meteo.com/v1/weather-warnings';
  static const String _geocodingBase =
      'https://geocoding-api.open-meteo.com/v1/search';

  static const List<String> _hourlyParams = [
    'temperature_2m',
    'relative_humidity_2m',
    'precipitation_probability',
    'precipitation',
    'weather_code',
    'wind_speed_10m',
    'wind_direction_10m',
    'uv_index',
    'visibility',
    'dew_point_2m',
    'apparent_temperature',
    'cloud_cover',
    'pressure_msl',
  ];

  static const List<String> _dailyParams = [
    'temperature_2m_max',
    'temperature_2m_min',
    'precipitation_probability_max',
    'precipitation_sum',
    'weather_code',
    'sunrise',
    'sunset',
    'uv_index_max',
    'wind_speed_10m_max',
  ];

  static const List<String> _currentParams = [
    'temperature_2m',
    'relative_humidity_2m',
    'apparent_temperature',
    'precipitation',
    'weather_code',
    'wind_speed_10m',
    'wind_direction_10m',
    'pressure_msl',
    'uv_index',
    'visibility',
    'is_day',
    'cloud_cover',
  ];

  final WeatherCache _cache;
  final http.Client _client;
  final Map<String, Future<Map<String, dynamic>>> _inFlight = {};
  int _cacheGeneration = 0;

  OpenMeteoApiService({http.Client? client, WeatherCache? cache})
      : _cache = cache ?? WeatherCache(),
        _client = client ?? http.Client();

  bool _bypassCache = false;

  void invalidateCache() {
    _cacheGeneration++;
    _cache.clear();
    // Requests cannot be force-cancelled through package:http, but their
    // results must not repopulate a cache that was explicitly invalidated.
    _inFlight.clear();
  }

  void setBypassCache(bool bypass) {
    _bypassCache = bypass;
  }

  Future<Map<String, dynamic>> fetchWeatherData(
    double lat,
    double lon, {
    bool force = false,
  }) async {
    if (!force && !_bypassCache) {
      final cached = _cache.getForecast(lat, lon);
      if (cached != null) return cached;
    }

    final key = 'forecast:${_key(lat, lon)}';
    return _singleFlight(
      key,
      () async {
        final generation = _cacheGeneration;
        final uri = Uri.parse(_forecastBase).replace(queryParameters: {
          'latitude': lat.toString(),
          'longitude': lon.toString(),
          'current': _currentParams.join(','),
          'hourly': _hourlyParams.join(','),
          'daily': _dailyParams.join(','),
          'timezone': 'auto',
          'forecast_days': '7',
        });
        final data = await _getJson(uri, const Duration(seconds: 12));
        if (data['current'] is! Map) {
          throw const ApiException('Provider returned no current weather data');
        }
        if (generation == _cacheGeneration) {
          _cache.putForecast(lat, lon, data);
        }
        return data;
      },
    );
  }

  Future<Map<String, dynamic>> fetchAirQuality(
    double lat,
    double lon, {
    bool force = false,
  }) async {
    if (!force && !_bypassCache) {
      final cached = _cache.getAirQuality(lat, lon);
      if (cached != null) return cached;
    }

    final key = 'air-quality:${_key(lat, lon)}';
    return _singleFlight(
      key,
      () async {
        final generation = _cacheGeneration;
        final uri = Uri.parse(_airQualityBase).replace(queryParameters: {
          'latitude': lat.toString(),
          'longitude': lon.toString(),
          'current':
              'european_aqi,pm2_5,pm10,carbon_monoxide,nitrogen_dioxide,sulphur_dioxide,ozone',
          'timezone': 'auto',
        });
        final data = await _getJson(uri, const Duration(seconds: 12));
        if (generation == _cacheGeneration) {
          _cache.putAirQuality(lat, lon, data);
        }
        return data;
      },
    );
  }

  Future<Map<String, dynamic>> fetchWeatherWarnings(
    double lat,
    double lon, {
    bool force = false,
  }) async {
    if (!force && !_bypassCache) {
      final cached = _cache.getWarnings(lat, lon);
      if (cached != null) return cached;
    }

    final key = 'warnings:${_key(lat, lon)}';
    return _singleFlight(
      key,
      () async {
        final generation = _cacheGeneration;
        final uri = Uri.parse(_warningsBase).replace(queryParameters: {
          'latitude': lat.toString(),
          'longitude': lon.toString(),
          'timezone': 'auto',
        });
        final response = await _client.get(
          uri,
          headers: const {
            'Accept': 'application/json',
            'Accept-Encoding': 'gzip',
          },
        ).timeout(const Duration(seconds: 8));
        Map<String, dynamic> data;
        if (response.statusCode == 200) {
          data = _decodeObject(response.body);
        } else if (response.statusCode == 404) {
          data = const <String, dynamic>{'warnings': <String, dynamic>{}};
        } else {
          throw ApiException(
            'HTTP ${response.statusCode}: ${response.reasonPhrase}',
          );
        }
        if (generation == _cacheGeneration) {
          _cache.putWarnings(lat, lon, data);
        }
        return data;
      },
    );
  }

  Future<List<LocationData>> searchCities(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    if (!_bypassCache) {
      final cached = _cache.getGeocoding(trimmed);
      if (cached != null) {
        return cached
            .whereType<Map<String, dynamic>>()
            .map((r) => LocationData.fromGeoJson(r))
            .toList();
      }
    }

    final key = 'geocoding:${trimmed.toLowerCase()}';
    final data = await _singleFlight(
      key,
      () async {
        final generation = _cacheGeneration;
        final uri = Uri.parse(_geocodingBase).replace(queryParameters: {
          'name': trimmed,
          'count': '10',
          'language': 'en',
          'format': 'json',
        });
        final response =
            await _client.get(uri).timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) {
          throw ApiException(
            'HTTP ${response.statusCode}: ${response.reasonPhrase}',
          );
        }
        final decoded = _decodeObject(response.body);
        final rawResults = decoded['results'];
        final results = rawResults is List
            ? rawResults
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList()
            : <Map<String, dynamic>>[];
        if (generation == _cacheGeneration) {
          _cache.putGeocoding(trimmed, results);
        }
        return <String, dynamic>{'results': results};
      },
    );
    final results = (data['results'] as List).whereType<Map<String, dynamic>>();
    return results.map(LocationData.fromGeoJson).toList();
  }

  Future<Map<String, dynamic>> _singleFlight(
    String key,
    Future<Map<String, dynamic>> Function() operation,
  ) {
    final existing = _inFlight[key];
    if (existing != null) return existing;

    late final Future<Map<String, dynamic>> request;
    request = operation().whenComplete(() {
      if (identical(_inFlight[key], request)) _inFlight.remove(key);
    });
    _inFlight[key] = request;
    return request;
  }

  Future<Map<String, dynamic>> _getJson(Uri uri, Duration timeout) async {
    final response = await _client.get(
      uri,
      headers: const {
        'Accept': 'application/json',
        'Accept-Encoding': 'gzip',
      },
    ).timeout(timeout);
    if (response.statusCode != 200) {
      throw ApiException(
          'HTTP ${response.statusCode}: ${response.reasonPhrase}');
    }
    final data = _decodeObject(response.body);
    if (data['error'] == true) {
      throw ApiException(data['reason']?.toString() ?? 'Unknown API error');
    }
    return data;
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Convert malformed provider responses into a stable domain error.
    }
    throw const ApiException('Provider returned malformed JSON');
  }

  String _key(double lat, double lon) =>
      '${lat.toStringAsFixed(4)},${lon.toStringAsFixed(4)}';

  void dispose() {
    _inFlight.clear();
    _client.close();
  }
}

class ApiException implements Exception {
  final String message;
  const ApiException(this.message);

  @override
  String toString() => message;
}
