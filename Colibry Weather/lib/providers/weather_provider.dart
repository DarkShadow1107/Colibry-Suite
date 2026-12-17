import 'dart:async';

import 'package:flutter/material.dart';
import '../models/weather_data.dart';
import '../models/weather_alert.dart';
import '../models/forecast_data.dart';
import '../models/location_data.dart';
import '../services/weather_api_service.dart';
import '../services/location_service.dart';
import '../services/settings_service.dart';
import '../services/weather_widget_service.dart';
import '../services/weather_database.dart';

enum LoadingState { idle, loading, loaded, error }

class _CityCache {
  WeatherData? weather;
  List<HourlyForecast> hourlyForecast = [];
  List<DailyForecast> dailyForecast = [];
  Map<String, double?> airQualityData = {};
  int aqiLevel = 0;
  String aqiLabel = '--';
  LoadingState airQualityState = LoadingState.idle;
  DateTime? airQualityUpdatedAt;
  Future<void>? airQualityRequest;
  int airQualityRequestGeneration = 0;
  List<WeatherAlert> alerts = [];
  DateTime? alertsUpdatedAt;
  Future<void>? alertsRequest;
  int alertsRequestGeneration = 0;
  int forecastRequestGeneration = 0;
  Future<bool>? forecastRequest;
  int? forecastLocationGeneration;
  bool forceForecast = false;
  DateTime? lastUpdated;
}

class WeatherProvider extends ChangeNotifier with WidgetsBindingObserver {
  WeatherProvider({
    OpenMeteoApiService? apiService,
    LocationService? locationService,
  })  : _apiService = apiService ?? OpenMeteoApiService(),
        _locationService = locationService;

  final OpenMeteoApiService _apiService;
  LocationService? _locationService;
  final SettingsService _settingsService = SettingsService();
  final WeatherWidgetService _widgetService = WeatherWidgetService();
  final WeatherDatabase _weatherDatabase = WeatherDatabase.instance;
  Timer? _refreshTimer;
  Future<void>? _initializeFuture;
  int _locationGeneration = 0;
  bool _isDisposed = false;
  bool _isInitialized = false;

  LoadingState weatherState = LoadingState.idle;
  String? errorMessage;

  final Map<String, _CityCache> _cityCache = {};
  List<LocationData> savedLocations = [];
  int selectedLocationIndex = 0;

  String temperatureUnit = 'celsius';
  String windSpeedUnit = 'kmh';
  String pressureUnit = 'hpa';
  int refreshIntervalMinutes = 60;

  WeatherData? get currentWeather =>
      _cacheForIndex(selectedLocationIndex)?.weather;
  DateTime? get forecastUpdatedAt =>
      _cacheForIndex(selectedLocationIndex)?.lastUpdated;
  List<HourlyForecast> get hourlyForecast =>
      _cacheForIndex(selectedLocationIndex)?.hourlyForecast ?? [];
  List<DailyForecast> get dailyForecast =>
      _cacheForIndex(selectedLocationIndex)?.dailyForecast ?? [];
  Map<String, double?> get airQualityData =>
      _cacheForIndex(selectedLocationIndex)?.airQualityData ?? {};
  int get aqiLevel => _cacheForIndex(selectedLocationIndex)?.aqiLevel ?? 0;
  String get aqiLabel =>
      _cacheForIndex(selectedLocationIndex)?.aqiLabel ?? '--';
  LoadingState get airQualityState =>
      _cacheForIndex(selectedLocationIndex)?.airQualityState ??
      LoadingState.idle;

  LocationData? get currentLocation {
    if (savedLocations.isEmpty) return null;
    return savedLocations[_safeSelectedLocationIndex];
  }

  int get locationCount => savedLocations.length;

  int get _safeSelectedLocationIndex {
    if (savedLocations.isEmpty) return 0;
    return selectedLocationIndex.clamp(0, savedLocations.length - 1).toInt();
  }

  LocationData? _locationAt(int index) {
    if (index < 0 || index >= savedLocations.length) return null;
    return savedLocations[index];
  }

  _CityCache? _cacheForIndex(int index) {
    final location = _locationAt(index);
    return location == null ? null : _cityCache[_locationKey(location)];
  }

  _CityCache _ensureCache(int index) {
    final location = _locationAt(index);
    if (location == null) throw RangeError.index(index, savedLocations);
    return _cityCache.putIfAbsent(_locationKey(location), _CityCache.new);
  }

  bool _isCurrentLocation(int index, String key, {int? generation}) =>
      (generation == null || generation == _locationGeneration) &&
      index == selectedLocationIndex &&
      _locationAt(index) != null &&
      _locationKey(_locationAt(index)!) == key;

  WeatherData? weatherAt(int index) => _cacheForIndex(index)?.weather;
  List<HourlyForecast> hourlyAt(int index) =>
      _cacheForIndex(index)?.hourlyForecast ?? [];
  List<DailyForecast> dailyAt(int index) =>
      _cacheForIndex(index)?.dailyForecast ?? [];
  List<WeatherAlert> alertsAt(int index) => _cacheForIndex(index)?.alerts ?? [];
  List<WeatherAlert> get currentAlerts => alertsAt(selectedLocationIndex);

  Future<void> initialize() => _initializeFuture ??= _initialize();

  Future<void> _initialize() async {
    weatherState = LoadingState.loading;
    notifyListeners();
    try {
      final settings = await Future.wait<dynamic>([
        _settingsService.getTemperatureUnit(),
        _settingsService.getWindSpeedUnit(),
        _settingsService.getPressureUnit(),
        _settingsService.getRefreshIntervalMinutes(),
      ]);
      if (_isDisposed) return;
      temperatureUnit = settings[0] as String;
      windSpeedUnit = settings[1] as String;
      pressureUnit = settings[2] as String;
      refreshIntervalMinutes = (settings[3] as int).clamp(15, 1440).toInt();
      WidgetsBinding.instance.addObserver(this);
      _isInitialized = true;

      savedLocations = await _settingsService.getSavedLocations();
      final storedSelectedIndex =
          await _settingsService.getSelectedLocationIndex();
      if (_isDisposed) return;

      if (savedLocations.isEmpty) {
        try {
          final loc = await (_locationService ??= LocationService())
              .getCurrentLocation();
          savedLocations = [loc];
          await _saveLocations();
        } catch (_) {
          final defaultLoc = LocationData(
            name: 'London',
            country: 'United Kingdom',
            latitude: 51.5074,
            longitude: -0.1278,
          );
          savedLocations = [defaultLoc];
          await _saveLocations();
        }
      }

      selectedLocationIndex =
          storedSelectedIndex.clamp(0, savedLocations.length - 1).toInt();
      if (selectedLocationIndex != storedSelectedIndex) {
        await _settingsService.setSelectedLocationIndex(selectedLocationIndex);
      }

      // Widget location metadata is not part of the first-paint path.
      unawaited(_publishWidgetLocations());
      await refreshWeather();
      _scheduleRefreshTimer();
    } catch (error, stackTrace) {
      if (_isDisposed) return;
      weatherState =
          currentWeather == null ? LoadingState.error : LoadingState.loaded;
      errorMessage = error.toString();
      debugPrint('Weather initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      notifyListeners();
    }
  }

  Future<bool> _fetchAndCache(
    int index, {
    bool force = false,
    int? requestGeneration,
  }) {
    final loc = _locationAt(index);
    final generation = requestGeneration ?? _locationGeneration;
    if (loc == null || generation != _locationGeneration || _isDisposed) {
      return Future.value(false);
    }
    final cache = _ensureCache(index);
    final pending = cache.forecastRequest;
    if (pending != null &&
        cache.forecastLocationGeneration == generation &&
        (!force || cache.forceForecast)) {
      return pending;
    }
    cache.forecastLocationGeneration = generation;
    cache.forceForecast = force;
    late final Future<bool> request;
    request =
        _loadForecast(index, loc, cache, force, generation).whenComplete(() {
      if (identical(cache.forecastRequest, request)) {
        cache.forecastRequest = null;
      }
    });
    cache.forecastRequest = request;
    return request;
  }

  Future<bool> _loadForecast(
    int index,
    LocationData loc,
    _CityCache cache,
    bool force,
    int generation,
  ) async {
    final locationKey = _locationKey(loc);
    final forecastRequest = ++cache.forecastRequestGeneration;
    bool isCurrentRequest() =>
        !_isDisposed &&
        generation == _locationGeneration &&
        forecastRequest == cache.forecastRequestGeneration;

    try {
      // Hydrate the selected location immediately after process start. The
      // persisted response is also the source of truth for freshness, so a
      // restart does not trigger an unnecessary network request.
      if (cache.weather == null) {
        WeatherDbSnapshot? stored;
        try {
          stored = await _weatherDatabase.read(_locationKey(loc));
        } catch (error) {
          // A cache/database failure must not prevent a fresh network request.
          debugPrint('Weather cache could not be read: $error');
        }
        if (!isCurrentRequest()) return false;
        if (stored != null) {
          _applyForecastData(cache, stored.weather, stored.fetchedAt);
          if (_isCurrentLocation(index, locationKey, generation: generation)) {
            notifyListeners();
          }
        }
      }

      final age = cache.lastUpdated == null
          ? null
          : DateTime.now().difference(cache.lastUpdated!);
      final isFresh = age != null &&
          !age.isNegative &&
          age < Duration(minutes: refreshIntervalMinutes);
      if (!force && isFresh) {
        if (_isCurrentLocation(index, locationKey, generation: generation)) {
          unawaited(_publishCurrentWidgetSnapshot());
          unawaited(_fetchAirQualityForCache(index, generation: generation));
          unawaited(_fetchAlertsForCache(index, generation: generation));
        }
        return true;
      }

      // The forecast is the critical path. Render and publish it as soon as
      // it arrives; auxiliary requests continue concurrently afterward.
      final data = await _apiService.fetchWeatherData(
        loc.latitude,
        loc.longitude,
        force: force,
      );
      final timestamp = DateTime.now();
      if (!isCurrentRequest()) return false;

      _applyForecastData(cache, data, timestamp);
      // Persist after the first paint path so SQLite serialization cannot
      // delay the visible forecast on a cold start.
      unawaited(
        _weatherDatabase
            .write(_locationKey(loc), data, timestamp)
            .catchError((_) {}),
      );

      if (_isCurrentLocation(index, locationKey, generation: generation)) {
        unawaited(_publishCurrentWidgetSnapshot());
        errorMessage = null;
        weatherState = LoadingState.loaded;
        notifyListeners();
      }

      unawaited(_fetchAirQualityForCache(index, generation: generation));
      unawaited(_fetchAlertsForCache(index, generation: generation));
      return isCurrentRequest();
    } catch (e) {
      if (isCurrentRequest() &&
          _isCurrentLocation(index, locationKey, generation: generation)) {
        errorMessage = e.toString();
        // Keep usable cached content visible while reporting the failed
        // refresh instead of leaving the provider stuck in loading state.
        weatherState =
            cache.weather == null ? LoadingState.error : LoadingState.loaded;
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> refreshWeather({bool force = false}) async {
    if (_isDisposed) return;
    final loc = currentLocation;
    if (loc == null) return;
    final index = _safeSelectedLocationIndex;
    final locationKey = _locationKey(loc);
    final generation = _locationGeneration;

    weatherState = LoadingState.loading;
    errorMessage = null;
    notifyListeners();

    final loaded = await _fetchAndCache(
      index,
      force: force,
      requestGeneration: generation,
    );

    if (loaded &&
        _isCurrentLocation(index, locationKey, generation: generation) &&
        _cacheForIndex(index)?.weather != null) {
      weatherState = LoadingState.loaded;
      notifyListeners();
    }
  }

  Future<void> _fetchAlertsForCache(
    int index, {
    bool force = false,
    int? generation,
  }) async {
    final loc = _locationAt(index);
    if (loc == null) return;
    final requestGeneration = generation ?? _locationGeneration;
    final cache = _ensureCache(index);
    final locationKey = _locationKey(loc);
    final pending = cache.alertsRequest;
    if (pending != null) return pending;
    final lastUpdate = cache.alertsUpdatedAt;
    if (!force && lastUpdate != null) {
      final age = DateTime.now().difference(lastUpdate);
      if (!age.isNegative && age < const Duration(minutes: 10)) return;
    }
    final requestId = ++cache.alertsRequestGeneration;
    final request = _loadAlertsForCache(
      index,
      locationKey,
      loc,
      cache,
      generation: requestGeneration,
      requestId: requestId,
      force: force,
    );
    cache.alertsRequest = request;
    return request.whenComplete(() {
      if (identical(cache.alertsRequest, request)) cache.alertsRequest = null;
    });
  }

  Future<void> _loadAlertsForCache(
    int index,
    String locationKey,
    LocationData loc,
    _CityCache cache, {
    required int generation,
    required int requestId,
    required bool force,
  }) async {
    try {
      final data = await _apiService.fetchWeatherWarnings(
        loc.latitude,
        loc.longitude,
        force: force,
      );
      if (generation != _locationGeneration ||
          requestId != cache.alertsRequestGeneration ||
          _isDisposed) {
        return;
      }
      cache.alerts = WeatherAlert.fromApiResponse(data);
      cache.alertsUpdatedAt = DateTime.now();
      if (_isCurrentLocation(index, locationKey, generation: generation)) {
        notifyListeners();
      }
    } catch (_) {
      // Preserve the last valid warning set when a transient provider error
      // occurs.
    }
  }

  Future<void> _fetchAirQualityForCache(
    int index, {
    bool force = false,
    int? generation,
  }) {
    final loc = _locationAt(index);
    if (loc == null) return Future<void>.value();
    final requestGeneration = generation ?? _locationGeneration;
    final locationKey = _locationKey(loc);
    final cache = _ensureCache(index);

    final pending = cache.airQualityRequest;
    if (pending != null) return pending;

    final isFresh = cache.airQualityUpdatedAt != null &&
        DateTime.now().difference(cache.airQualityUpdatedAt!) <
            const Duration(minutes: 10);
    if (!force && cache.airQualityState == LoadingState.loaded && isFresh) {
      return Future<void>.value();
    }

    cache.airQualityState = LoadingState.loading;
    if (_isCurrentLocation(index, locationKey, generation: requestGeneration)) {
      notifyListeners();
    }

    final requestId = ++cache.airQualityRequestGeneration;
    final request = _loadAirQualityForCache(
      index,
      locationKey,
      loc,
      cache,
      generation: requestGeneration,
      requestId: requestId,
      force: force,
    );
    cache.airQualityRequest = request;
    return request.whenComplete(() {
      if (identical(cache.airQualityRequest, request)) {
        cache.airQualityRequest = null;
      }
    });
  }

  Future<void> _loadAirQualityForCache(
    int index,
    String locationKey,
    LocationData loc,
    _CityCache cache, {
    required int generation,
    required int requestId,
    required bool force,
  }) async {
    try {
      final data = await _apiService.fetchAirQuality(
        loc.latitude,
        loc.longitude,
        force: force,
      );
      if (generation != _locationGeneration ||
          requestId != cache.airQualityRequestGeneration ||
          _isDisposed) {
        return;
      }
      final current = data['current'] is Map
          ? Map<String, dynamic>.from(data['current'] as Map)
          : null;

      if (current != null) {
        cache.airQualityData = {
          'european_aqi': _toDouble(current['european_aqi']),
          'pm2_5': _toDouble(current['pm2_5']),
          'pm10': _toDouble(current['pm10']),
          'carbon_monoxide': _toDouble(current['carbon_monoxide']),
          'nitrogen_dioxide': _toDouble(current['nitrogen_dioxide']),
          'sulphur_dioxide': _toDouble(current['sulphur_dioxide']),
          'ozone': _toDouble(current['ozone']),
        };
        final aqi = cache.airQualityData['european_aqi'];
        cache.aqiLevel = aqi?.toInt() ?? 0;
        cache.aqiLabel = aqi == null ? '--' : _aqiLabel(cache.aqiLevel);
      } else {
        cache.airQualityData = {};
        cache.aqiLevel = 0;
        cache.aqiLabel = '--';
      }
      cache.airQualityUpdatedAt = DateTime.now();
      cache.airQualityState = LoadingState.loaded;
    } catch (_) {
      if (generation != _locationGeneration ||
          requestId != cache.airQualityRequestGeneration ||
          _isDisposed) {
        return;
      }
      cache.airQualityState = LoadingState.error;
    }

    if (_isCurrentLocation(index, locationKey, generation: generation)) {
      notifyListeners();
    }
  }

  Future<void> fetchAirQuality({bool force = false}) async {
    await _fetchAirQualityForCache(_safeSelectedLocationIndex, force: force);
  }

  void switchLocation(int index) {
    if (index >= 0 && index < savedLocations.length) {
      if (index == selectedLocationIndex) return;
      _locationGeneration++;
      selectedLocationIndex = index;
      unawaited(_publishWidgetLocations());
      unawaited(_settingsService.setSelectedLocationIndex(index));
      weatherState = _cacheForIndex(index)?.weather != null
          ? LoadingState.loaded
          : LoadingState.loading;
      notifyListeners();
      unawaited(refreshWeather());
    }
  }

  Future<void> addLocation(LocationData location) async {
    final exists = savedLocations.any(
      (l) =>
          (l.latitude - location.latitude).abs() < 0.001 &&
          (l.longitude - location.longitude).abs() < 0.001,
    );
    if (!exists) {
      savedLocations.add(location);
      selectedLocationIndex = savedLocations.length - 1;
      final generation = ++_locationGeneration;
      final locationKey = _locationKey(location);
      await _saveLocations();
      await _settingsService.setSelectedLocationIndex(selectedLocationIndex);
      await _publishWidgetLocations();
      if (!_isCurrentLocation(
        selectedLocationIndex,
        locationKey,
        generation: generation,
      )) {
        return;
      }
      notifyListeners();
      await _fetchAndCache(
        selectedLocationIndex,
        force: true,
        requestGeneration: generation,
      );
      if (_isCurrentLocation(
            selectedLocationIndex,
            locationKey,
            generation: generation,
          ) &&
          _cacheForIndex(selectedLocationIndex)?.weather != null) {
        weatherState = LoadingState.loaded;
        notifyListeners();
      }
    }
  }

  Future<void> removeLocation(int index) async {
    if (savedLocations.length <= 1 ||
        index < 0 ||
        index >= savedLocations.length) {
      return;
    }
    final removedKey = _locationKey(savedLocations[index]);
    _locationGeneration++;
    _cityCache.remove(removedKey);
    savedLocations.removeAt(index);
    if (index < selectedLocationIndex) {
      selectedLocationIndex--;
    }
    if (selectedLocationIndex >= savedLocations.length) {
      selectedLocationIndex = savedLocations.length - 1;
    }
    unawaited(_weatherDatabase.remove(removedKey).catchError((_) {}));
    await _saveLocations();
    await _settingsService.setSelectedLocationIndex(selectedLocationIndex);
    await _publishWidgetLocations();
    unawaited(refreshWeather());
    notifyListeners();
  }

  Future<void> setTemperatureUnit(String unit) async {
    temperatureUnit = unit;
    await _settingsService.setTemperatureUnit(unit);
    await _publishCurrentWidgetSnapshot();
    notifyListeners();
  }

  Future<void> setWindSpeedUnit(String unit) async {
    windSpeedUnit = unit;
    await _settingsService.setWindSpeedUnit(unit);
    await _publishCurrentWidgetSnapshot();
    notifyListeners();
  }

  Future<void> setPressureUnit(String unit) async {
    pressureUnit = unit;
    await _settingsService.setPressureUnit(unit);
    notifyListeners();
  }

  Future<void> setRefreshIntervalMinutes(int minutes) async {
    refreshIntervalMinutes = minutes.clamp(15, 1440).toInt();
    await _settingsService.setRefreshIntervalMinutes(refreshIntervalMinutes);
    _scheduleRefreshTimer();
    notifyListeners();
  }

  Future<void> _publishWidgetLocations() => _widgetService.publishLocations(
        savedLocations,
        selectedIndex: _safeSelectedLocationIndex,
      );

  Future<void> _publishCurrentWidgetSnapshot() async {
    final weather = currentWeather;
    final location = currentLocation;
    if (weather == null || location == null) return;
    final index = _safeSelectedLocationIndex;
    final cache = _cacheForIndex(index);
    final fetchedAt = cache?.lastUpdated;
    if (fetchedAt == null) return;
    await _widgetService.publish(
      cityIndex: index,
      weather: weather,
      location: location,
      temperatureUnit: temperatureUnit,
      windSpeedUnit: windSpeedUnit,
      hourly: cache?.hourlyForecast ?? const [],
      daily: cache?.dailyForecast ?? const [],
      fetchedAt: fetchedAt,
    );
  }

  double get displayTemperature =>
      _convertTemp(currentWeather?.temperature ?? 0);
  double get displayFeelsLike => _convertTemp(
        currentWeather?.feelsLike ?? currentWeather?.temperature ?? 0,
      );
  String get displayTempUnit => temperatureUnit == 'fahrenheit' ? '°F' : '°C';

  double _convertTemp(double celsius) {
    if (temperatureUnit == 'fahrenheit') {
      return (celsius * 9 / 5) + 32;
    }
    return celsius;
  }

  double get displayWindSpeed =>
      _convertWindSpeed(currentWeather?.windSpeed ?? 0);
  String get displayWindUnit => windSpeedUnit == 'mph' ? 'mph' : 'km/h';

  double _convertWindSpeed(double kmh) {
    if (windSpeedUnit == 'mph') {
      return kmh * 0.621371;
    }
    return kmh;
  }

  double get displayPressure => _convertPressure(currentWeather?.pressure ?? 0);
  String get displayPressureUnit => pressureUnit == 'inhg' ? 'inHg' : 'hPa';

  double _convertPressure(double hpa) {
    if (pressureUnit == 'inhg') {
      return hpa * 0.02953;
    }
    return hpa;
  }

  String getWindDirection(int degrees) {
    if (degrees >= 337.5 || degrees < 22.5) return 'N';
    if (degrees >= 22.5 && degrees < 67.5) return 'NE';
    if (degrees >= 67.5 && degrees < 112.5) return 'E';
    if (degrees >= 112.5 && degrees < 157.5) return 'SE';
    if (degrees >= 157.5 && degrees < 202.5) return 'S';
    if (degrees >= 202.5 && degrees < 247.5) return 'SW';
    if (degrees >= 247.5 && degrees < 292.5) return 'W';
    return 'NW';
  }

  Future<void> _saveLocations() async {
    await _settingsService.saveLocations(savedLocations);
  }

  void _scheduleRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    final state = WidgetsBinding.instance.lifecycleState;
    if (_isDisposed || (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    _refreshTimer = Timer.periodic(
      Duration(minutes: refreshIntervalMinutes),
      (_) => refreshWeather(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleRefreshTimer();
      if (_isInitialized && !_isDisposed) unawaited(refreshWeather());
    } else {
      // Stop periodic refreshes and reject late completions from this view.
      _refreshTimer?.cancel();
      _refreshTimer = null;
      _locationGeneration++;
    }
  }

  String _locationKey(LocationData location) =>
      '${location.latitude.toStringAsFixed(4)},${location.longitude.toStringAsFixed(4)}';

  void _applyForecastData(
    _CityCache cache,
    Map<String, dynamic> data,
    DateTime fetchedAt,
  ) {
    cache.weather = WeatherData.fromJson(data, timestamp: fetchedAt);
    cache.lastUpdated = fetchedAt;

    final hourlyList = data['hourly'] as Map<String, dynamic>?;
    if (hourlyList != null && hourlyList['time'] is List) {
      final count = (hourlyList['time'] as List).length;
      cache.hourlyForecast = List.generate(
        count.clamp(0, 48),
        (i) => HourlyForecast.fromJson(data, i),
      );
    } else {
      cache.hourlyForecast = [];
    }

    final dailyList = data['daily'] as Map<String, dynamic>?;
    if (dailyList != null && dailyList['time'] is List) {
      final count = (dailyList['time'] as List).length;
      cache.dailyForecast = List.generate(
        count.clamp(0, 7),
        (i) => DailyForecast.fromJson(data, i),
      );
    } else {
      cache.dailyForecast = [];
    }
  }

  double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString());
  }

  String _aqiLabel(int level) {
    if (level <= 20) return 'Good';
    if (level <= 40) return 'Fair';
    if (level <= 60) return 'Moderate';
    if (level <= 80) return 'Poor';
    if (level <= 100) return 'Very Poor';
    return 'Extremely Poor';
  }

  @override
  void dispose() {
    _isDisposed = true;
    _locationGeneration++;
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _apiService.dispose();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }
}
