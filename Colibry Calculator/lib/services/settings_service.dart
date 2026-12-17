import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class SettingsService {
  static const _themeKey = 'zenith_calc_theme';
  static const _historyKey = 'zenith_calc_history';
  static const _memoryKey = 'zenith_calc_memory';
  static const _modeKey = 'zenith_calc_mode';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String> getTheme() async {
    try {
      final p = await prefs;
      return p.getString(_themeKey) ?? 'Midnight Aurora';
    } catch (e) {
      debugPrint('Error loading theme: $e');
      return 'Midnight Aurora';
    }
  }

  Future<void> setTheme(String name) async {
    try {
      final p = await prefs;
      await p.setString(_themeKey, name);
    } catch (e) {
      debugPrint('Error saving theme: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getHistory() async {
    try {
      final p = await prefs;
      final raw = p.getString(_historyKey);
      if (raw == null || raw.isEmpty) return [];

      final decoded = json.decode(raw);
      if (decoded is! List) return [];

      return decoded
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
    } catch (e) {
      debugPrint('Error loading history: $e');
      return [];
    }
  }

  Future<void> saveHistory(List<Map<String, dynamic>> history) async {
    try {
      final p = await prefs;
      await p.setString(_historyKey, json.encode(history));
    } catch (e) {
      debugPrint('Error saving history: $e');
    }
  }

  Future<double> getMemory() async {
    try {
      final p = await prefs;
      final value = p.get(_memoryKey);
      if (value is num && value.isFinite) return value.toDouble();
    } catch (e) {
      debugPrint('Error loading memory: $e');
    }
    return 0.0;
  }

  Future<void> setMemory(double value) async {
    try {
      final p = await prefs;
      await p.setDouble(_memoryKey, value.isFinite ? value : 0.0);
    } catch (e) {
      debugPrint('Error saving memory: $e');
    }
  }

  Future<int> getMode() async {
    try {
      final p = await prefs;
      final value = p.get(_modeKey);
      if (value is int) return value;
      if (value is num && value.isFinite) return value.toInt();
    } catch (e) {
      debugPrint('Error loading mode: $e');
    }
    return 0;
  }

  Future<void> setMode(int mode) async {
    try {
      final p = await prefs;
      await p.setInt(_modeKey, mode);
    } catch (e) {
      debugPrint('Error saving mode: $e');
    }
  }
}
