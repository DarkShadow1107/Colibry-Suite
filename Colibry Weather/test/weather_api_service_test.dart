import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zenith_weather/models/location_data.dart';
import 'package:zenith_weather/providers/weather_provider.dart';
import 'package:zenith_weather/services/weather_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('coalesces simultaneous forecast requests', () async {
    var requestCount = 0;
    final client = MockClient((_) async {
      requestCount++;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return http.Response(
        jsonEncode(<String, dynamic>{
          'current': <String, dynamic>{'temperature_2m': 20},
        }),
        200,
      );
    });
    final service = OpenMeteoApiService(client: client);

    final results = await Future.wait([
      service.fetchWeatherData(1, 2),
      service.fetchWeatherData(1, 2),
    ]);

    expect(requestCount, 1);
    expect(results[0]['current'], isNotNull);
    service.dispose();
  });

  test('invalidating the cache prevents an old response from being reused',
      () async {
    final firstResponse = Completer<http.Response>();
    final secondResponse = Completer<http.Response>();
    var requestCount = 0;
    final client = MockClient((_) {
      requestCount++;
      return requestCount == 1 ? firstResponse.future : secondResponse.future;
    });
    final service = OpenMeteoApiService(client: client);

    final first = service.fetchWeatherData(1, 2);
    service.invalidateCache();
    final second = service.fetchWeatherData(1, 2);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    expect(requestCount, 2);

    firstResponse.complete(
      http.Response(
        jsonEncode(<String, dynamic>{
          'current': <String, dynamic>{'temperature_2m': 1},
        }),
        200,
      ),
    );
    secondResponse.complete(
      http.Response(
        jsonEncode(<String, dynamic>{
          'current': <String, dynamic>{'temperature_2m': 2},
        }),
        200,
      ),
    );
    await Future.wait([first, second]);

    final cached = await service.fetchWeatherData(1, 2);
    expect(cached['current']['temperature_2m'], 2);
    expect(requestCount, 2);
    service.dispose();
  });

  test('rejects a response without current weather data', () async {
    final client = MockClient(
      (_) async => http.Response(jsonEncode(<String, dynamic>{}), 200),
    );
    final service = OpenMeteoApiService(client: client);

    expect(
      service.fetchWeatherData(1, 2),
      throwsA(isA<ApiException>()),
    );
    service.dispose();
  });

  test('keeps an explicit error state when no cached forecast exists',
      () async {
    final provider = WeatherProvider(apiService: _FailingWeatherApi());
    provider.savedLocations = [
      LocationData(
        name: 'Test city',
        country: 'Test country',
        latitude: 1,
        longitude: 2,
      ),
    ];

    await provider.refreshWeather();

    expect(provider.weatherState, LoadingState.error);
    expect(provider.currentWeather, isNull);
    expect(provider.errorMessage, contains('offline'));
    provider.dispose();
  });

  test('shares a forced refresh and keeps a saved forecast after failure',
      () async {
    final api = _ControlledForecastApi();
    final provider = WeatherProvider(apiService: api);
    addTearDown(provider.dispose);
    provider.savedLocations = [
      LocationData(name: 'Test city', latitude: 1, longitude: 2),
    ];
    final first = provider.refreshWeather(force: true);
    final second = provider.refreshWeather(force: true);
    await api.firstRequest.future;
    api.forecast.complete({
      'current': {'temperature_2m': 14},
    });
    await Future.wait([first, second]);
    final updated = provider.forecastUpdatedAt;
    expect(api.forecastCalls, 1);
    expect(updated, isNotNull);
    expect(provider.currentWeather?.temperature, 14);

    await provider.refreshWeather(force: true);
    expect(provider.forecastUpdatedAt, updated);
    expect(provider.currentWeather?.temperature, 14);
    expect(provider.weatherState, LoadingState.loaded);
    expect(provider.errorMessage, contains('offline'));
  });
}

class _ControlledForecastApi extends OpenMeteoApiService {
  final firstRequest = Completer<void>();
  final forecast = Completer<Map<String, dynamic>>();
  int forecastCalls = 0;

  _ControlledForecastApi()
      : super(client: MockClient((_) async => http.Response('{}', 200)));

  @override
  Future<Map<String, dynamic>> fetchWeatherData(
    double lat,
    double lon, {
    bool force = false,
  }) async {
    if (++forecastCalls != 1) throw const ApiException('offline');
    firstRequest.complete();
    return forecast.future;
  }
}

class _FailingWeatherApi extends OpenMeteoApiService {
  @override
  Future<Map<String, dynamic>> fetchWeatherData(
    double lat,
    double lon, {
    bool force = false,
  }) async {
    throw const ApiException('offline');
  }
}
