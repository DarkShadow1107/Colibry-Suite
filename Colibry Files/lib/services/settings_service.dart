import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class SettingsService {
  static const _themeKey = 'zenith_files_theme';
  static const _viewModeKey = 'zenith_files_view_mode';
  static const _sortModeKey = 'zenith_files_sort_mode';
  static const _sortAscKey = 'zenith_files_sort_ascending';
  static const _lastPathKey = 'zenith_files_last_path';
  static const _favoritesKey = 'zenith_files_favorites';
  static const _recentFilesKey = 'zenith_files_recent';
  static const _storageLocationsKey = 'zenith_files_storage_locations';
  static const _showHiddenKey = 'zenith_files_show_hidden';
  static const _trashRetentionKey = 'zenith_files_trash_retention_days';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String> getTheme() async {
    final p = await prefs;
    return p.getString(_themeKey) ?? 'Midnight Aurora';
  }

  Future<void> setTheme(String name) async {
    final p = await prefs;
    await p.setString(_themeKey, name);
  }

  Future<int> getViewMode() async {
    final p = await prefs;
    return p.getInt(_viewModeKey) ?? 0;
  }

  Future<void> setViewMode(int mode) async {
    final p = await prefs;
    await p.setInt(_viewModeKey, mode);
  }

  Future<int> getSortMode() async {
    final p = await prefs;
    return p.getInt(_sortModeKey) ?? 0;
  }

  Future<void> setSortMode(int mode) async {
    final p = await prefs;
    await p.setInt(_sortModeKey, mode);
  }

  Future<bool> getSortAscending() async {
    final p = await prefs;
    return p.getBool(_sortAscKey) ?? true;
  }

  Future<void> setSortAscending(bool ascending) async {
    final p = await prefs;
    await p.setBool(_sortAscKey, ascending);
  }

  Future<String> getLastPath() async {
    final p = await prefs;
    return p.getString(_lastPathKey) ?? '/storage/emulated/0';
  }

  Future<void> setLastPath(String path) async {
    final p = await prefs;
    await p.setString(_lastPathKey, path);
  }

  Future<List<String>> getFavorites() async {
    final p = await prefs;
    final raw = p.getString(_favoritesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.cast<String>();
    } catch (e) {
      debugPrint('Error loading favorites: $e');
      return [];
    }
  }

  Future<void> setFavorites(List<String> favorites) async {
    final p = await prefs;
    await p.setString(_favoritesKey, json.encode(favorites));
  }

  Future<void> saveFavorites(List<String> favorites) async {
    await setFavorites(favorites);
  }

  Future<List<String>> getRecentFiles() async {
    final p = await prefs;
    final raw = p.getString(_recentFilesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw);
      if (list is! List) return [];
      return list.whereType<String>().where((path) => path.isNotEmpty).toList();
    } catch (e) {
      debugPrint('Error loading recent files: $e');
      return [];
    }
  }

  Future<void> setRecentFiles(List<String> paths) async {
    final p = await prefs;
    await p.setString(_recentFilesKey, json.encode(paths));
  }

  Future<List<String>> getStorageLocations() async {
    final p = await prefs;
    final raw = p.getString(_storageLocationsKey);
    if (raw == null || raw.isEmpty) return ['/storage/emulated/0'];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.cast<String>();
    } catch (e) {
      debugPrint('Error loading storage locations: $e');
      return ['/storage/emulated/0'];
    }
  }

  Future<void> setStorageLocations(List<String> locations) async {
    final p = await prefs;
    await p.setString(_storageLocationsKey, json.encode(locations));
  }

  Future<bool> getShowHidden() async {
    final p = await prefs;
    return p.getBool(_showHiddenKey) ?? true;
  }

  Future<void> setShowHidden(bool show) async {
    final p = await prefs;
    await p.setBool(_showHiddenKey, show);
  }

  /// Days a file stays in the trash before it is erased. Zero means delete
  /// immediately and never keep a copy.
  Future<int> getTrashRetentionDays() async {
    final p = await prefs;
    final value = p.getInt(_trashRetentionKey) ?? 30;
    return [0, 7, 14, 30, 60, 90].contains(value) ? value : 30;
  }

  Future<void> setTrashRetentionDays(int days) async {
    final p = await prefs;
    final value = [0, 7, 14, 30, 60, 90].contains(days) ? days : 30;
    await p.setInt(_trashRetentionKey, value);
  }
}
