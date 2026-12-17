import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_data.dart';

class SettingsService {
  static const String _savedLocationsKey = 'saved_locations';
  static const String _selectedLocationIndexKey = 'selected_location_index';
  static const String _temperatureUnitKey = 'temperature_unit';
  static const String _windSpeedUnitKey = 'wind_speed_unit';
  static const String _pressureUnitKey = 'pressure_unit';
  static const String _themeIndexKey = 'theme_index';
  static const String _refreshIntervalMinutesKey = 'refresh_interval_minutes';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<List<LocationData>> getSavedLocations() async {
    final p = await prefs;
    final data = p.getStringList(_savedLocationsKey) ?? [];
    final locations = <LocationData>[];
    for (final value in data) {
      try {
        final decoded = json.decode(value);
        if (decoded is Map) {
          locations
              .add(LocationData.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {
        // A bad entry must not hide the other saved locations.
      }
    }
    return locations;
  }

  Future<void> saveLocations(List<LocationData> locations) async {
    final p = await prefs;
    final data = locations.map((l) => json.encode(l.toJson())).toList();
    await p.setStringList(_savedLocationsKey, data);
  }

  Future<int> getSelectedLocationIndex() async {
    final p = await prefs;
    return p.getInt(_selectedLocationIndexKey) ?? 0;
  }

  Future<void> setSelectedLocationIndex(int index) async {
    final p = await prefs;
    await p.setInt(_selectedLocationIndexKey, index);
  }

  Future<String> getTemperatureUnit() async {
    final p = await prefs;
    return p.getString(_temperatureUnitKey) ?? 'celsius';
  }

  Future<void> setTemperatureUnit(String unit) async {
    final p = await prefs;
    await p.setString(_temperatureUnitKey, unit);
  }

  Future<String> getWindSpeedUnit() async {
    final p = await prefs;
    return p.getString(_windSpeedUnitKey) ?? 'kmh';
  }

  Future<void> setWindSpeedUnit(String unit) async {
    final p = await prefs;
    await p.setString(_windSpeedUnitKey, unit);
  }

  Future<String> getPressureUnit() async {
    final p = await prefs;
    return p.getString(_pressureUnitKey) ?? 'hpa';
  }

  Future<void> setPressureUnit(String unit) async {
    final p = await prefs;
    await p.setString(_pressureUnitKey, unit);
  }

  Future<int> getThemeIndex() async {
    final p = await prefs;
    return p.getInt(_themeIndexKey) ?? 0;
  }

  Future<void> setThemeIndex(int index) async {
    final p = await prefs;
    await p.setInt(_themeIndexKey, index);
  }

  Future<int> getRefreshIntervalMinutes() async {
    final p = await prefs;
    return p.getInt(_refreshIntervalMinutesKey) ?? 60;
  }

  Future<void> setRefreshIntervalMinutes(int minutes) async {
    final p = await prefs;
    await p.setInt(_refreshIntervalMinutesKey, minutes.clamp(15, 1440).toInt());
  }
}

class RefreshIntervalSettings {
  static const List<int> presetMinutes = [60, 240, 360, 480, 720, 1440];

  static String labelFor(int minutes) {
    switch (minutes) {
      case 60:
        return 'Hourly';
      case 240:
        return 'Every 4 hours';
      case 360:
        return 'Every 6 hours';
      case 480:
        return 'Every 8 hours';
      case 720:
        return 'Every 12 hours';
      case 1440:
        return 'Every 24 hours';
      default:
        final hours = minutes ~/ 60;
        final remainder = minutes % 60;
        if (hours == 0) return 'Every $minutes minutes';
        if (remainder == 0) return 'Every $hours hours';
        return 'Every ${hours}h ${remainder}m';
    }
  }
}
