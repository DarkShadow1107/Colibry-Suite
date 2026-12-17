import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/alarm_model.dart';
import '../models/world_city.dart';

class SettingsService {
  static const _alarmsKey = 'alarms_json';
  static const _alarmsSchemaKey = 'alarms_schema_version';
  static const _currentAlarmsSchema = 2;
  static const _worldCitiesKey = 'world_clock_cities_json';

  static Future<void> saveAlarms(List<AlarmModel> alarms) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = alarms.map((a) => a.toJson()).toList();
      // Store the payload marker on each alarm as well as in preferences so a
      // partially completed migration can still be read safely.
      if (!await prefs.setString(_alarmsKey, jsonEncode(data)) ||
          !await prefs.setInt(_alarmsSchemaKey, _currentAlarmsSchema)) {
        throw StateError('SharedPreferences rejected alarms');
      }
    } catch (error, stackTrace) {
      _logPersistenceError('save alarms', error, stackTrace);
    }
  }

  static Future<List<AlarmModel>> loadAlarms() async {
    return await loadAlarmsSafely() ?? <AlarmModel>[];
  }

  /// Returns null when storage itself could not be read. An empty list is a
  /// valid, successfully loaded state and must not be confused with a read
  /// failure because the provider should never overwrite good data with an
  /// empty snapshot after an I/O error.
  static Future<List<AlarmModel>?> loadAlarmsSafely() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_alarmsKey);
      if (stored == null || stored.isEmpty) return [];

      final decoded = jsonDecode(stored);
      if (decoded is! List) return null;
      final schemaVersion = prefs.getInt(_alarmsSchemaKey) ?? 1;
      final legacyRepeatDays = schemaVersion < _currentAlarmsSchema;
      final alarms = <AlarmModel>[];
      final seenIds = <String>{};

      for (final raw in decoded) {
        final alarm = AlarmModel.tryFromJson(
          raw,
          legacyRepeatDays: legacyRepeatDays,
        );
        if (alarm == null || !seenIds.add(alarm.id)) continue;
        alarms.add(alarm);
      }
      return alarms;
    } catch (error, stackTrace) {
      _logPersistenceError('load alarms', error, stackTrace);
      return null;
    }
  }

  static void _logPersistenceError(
    String operation,
    Object error,
    StackTrace stackTrace,
  ) {
    debugPrint('Clock could not $operation: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  static Future<void> saveWorldCities(List<WorldCity> cities) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = cities.map((city) => city.toJson()).toList(growable: false);
      if (!await prefs.setString(_worldCitiesKey, jsonEncode(data))) {
        throw StateError('SharedPreferences rejected world-clock cities');
      }
    } catch (error, stackTrace) {
      _logPersistenceError('save world-clock cities', error, stackTrace);
    }
  }

  static Future<List<WorldCity>> loadWorldCities() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_worldCitiesKey);
      if (stored == null || stored.isEmpty) return [];
      final decoded = jsonDecode(stored);
      if (decoded is! List) return [];

      final cities = <WorldCity>[];
      final seenCities = <String>{};
      for (final raw in decoded) {
        try {
          if (raw is! Map) continue;
          final city = WorldCity.fromJson(Map<String, dynamic>.from(raw));
          if (seenCities.add(city.id)) cities.add(city);
        } catch (_) {
          // Salvage valid cities instead of losing the whole world-clock list.
        }
      }
      return cities;
    } catch (error, stackTrace) {
      _logPersistenceError('load world-clock cities', error, stackTrace);
      return [];
    }
  }
}
