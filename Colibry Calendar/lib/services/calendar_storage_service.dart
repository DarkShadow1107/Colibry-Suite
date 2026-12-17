import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/calendar_event.dart';

class CalendarStorageService {
  static const _eventsKey = 'calendar_events';
  static const _schemaKey = 'calendar_storage_schema';
  static const _schemaVersion = 2;

  Future<List<CalendarEvent>> loadEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedSchema = prefs.getInt(_schemaKey);
      final jsonString = prefs.getString(_eventsKey);
      if (storedSchema != null && storedSchema > _schemaVersion) {
        throw StateError('Calendar data was written by a newer version');
      }
      if (jsonString == null) {
        if (storedSchema == null) {
          try {
            await prefs.setInt(_schemaKey, _schemaVersion);
          } catch (error) {
            debugPrint('Calendar storage schema could not be updated: $error');
          }
        }
        return [];
      }
      final decoded = jsonDecode(jsonString);
      if (decoded is! List) {
        throw const FormatException('Calendar snapshot is not a list');
      }

      final events = <CalendarEvent>[];
      for (final item in decoded) {
        if (item is! Map) throw const FormatException('Invalid calendar event');
        try {
          events.add(
            CalendarEvent.fromJson(Map<String, dynamic>.from(item)),
          );
        } catch (error) {
          throw FormatException('Invalid saved calendar event: $error');
        }
      }
      if (storedSchema == null || storedSchema < _schemaVersion) {
        try {
          await prefs.setInt(_schemaKey, _schemaVersion);
        } catch (error) {
          debugPrint('Calendar storage schema could not be updated: $error');
        }
      }
      return events;
    } catch (error) {
      debugPrint('Calendar events could not be loaded: $error');
      rethrow;
    }
  }

  Future<void> saveEvents(List<CalendarEvent> events) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(events.map((e) => e.toJson()).toList());
    if (!await prefs.setString(_eventsKey, jsonString) ||
        !await prefs.setInt(_schemaKey, _schemaVersion)) {
      throw StateError('SharedPreferences rejected calendar events');
    }
  }

  Future<void> clearEvents() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_eventsKey);
  }
}
