import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class SettingsService {
  static const _prefix = 'zenith_gallery_';
  static const _themeKey = '${_prefix}theme';
  static const _viewModeKey = '${_prefix}view_mode';
  static const _sortOrderKey = '${_prefix}sort_order';
  static const _albumSortKey = '${_prefix}album_sort';
  static const _showHiddenKey = '${_prefix}show_hidden';
  static const _gridSizeKey = '${_prefix}grid_size';
  static const _videoAutoplayKey = '${_prefix}video_autoplay';
  static const _favoritesKey = '${_prefix}favorites';
  static const _albumsKey = '${_prefix}albums';
  static const _permissionGrantedKey = '${_prefix}permission_granted';
  static const _fullStorageAccessKey = '${_prefix}full_storage_access';
  static const _autoEnhanceKey = '${_prefix}auto_enhance';
  static const _storageStatsDismissedKey = '${_prefix}storage_stats_dismissed';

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

  Future<String> getViewMode() async {
    final p = await prefs;
    return p.getString(_viewModeKey) ?? 'grid';
  }

  Future<void> setViewMode(String mode) async {
    final p = await prefs;
    await p.setString(_viewModeKey, mode);
  }

  Future<String> getSortOrder() async {
    final p = await prefs;
    return p.getString(_sortOrderKey) ?? 'date_desc';
  }

  Future<void> setSortOrder(String order) async {
    final p = await prefs;
    await p.setString(_sortOrderKey, order);
  }

  Future<String> getAlbumSort() async {
    final p = await prefs;
    return p.getString(_albumSortKey) ?? 'name';
  }

  Future<void> setAlbumSort(String sort) async {
    final p = await prefs;
    await p.setString(_albumSortKey, sort);
  }

  Future<bool> getShowHidden() async {
    final p = await prefs;
    return p.getBool(_showHiddenKey) ?? false;
  }

  Future<void> setShowHidden(bool show) async {
    final p = await prefs;
    await p.setBool(_showHiddenKey, show);
  }

  Future<int> getGridSize() async {
    final p = await prefs;
    return p.getInt(_gridSizeKey) ?? 1;
  }

  Future<void> setGridSize(int size) async {
    final p = await prefs;
    await p.setInt(_gridSizeKey, size);
  }

  Future<bool> getVideoAutoplay() async {
    final p = await prefs;
    return p.getBool(_videoAutoplayKey) ?? true;
  }

  Future<void> setVideoAutoplay(bool autoplay) async {
    final p = await prefs;
    await p.setBool(_videoAutoplayKey, autoplay);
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

  Future<void> saveFavorites(List<String> favorites) async {
    final p = await prefs;
    await p.setString(_favoritesKey, json.encode(favorites));
  }

  Future<List<Map<String, dynamic>>> getAlbums() async {
    final p = await prefs;
    final raw = p.getString(_albumsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error loading albums: $e');
      return [];
    }
  }

  Future<void> saveAlbums(List<Map<String, dynamic>> albums) async {
    final p = await prefs;
    await p.setString(_albumsKey, json.encode(albums));
  }

  Future<bool> getPermissionGranted() async {
    final p = await prefs;
    return p.getBool(_permissionGrantedKey) ?? false;
  }

  Future<void> setPermissionGranted(bool granted) async {
    final p = await prefs;
    await p.setBool(_permissionGrantedKey, granted);
  }

  Future<bool> getFullStorageAccess() async {
    final p = await prefs;
    return p.getBool(_fullStorageAccessKey) ?? false;
  }

  Future<void> setFullStorageAccess(bool enabled) async {
    final p = await prefs;
    await p.setBool(_fullStorageAccessKey, enabled);
  }

  Future<bool> getAutoEnhance() async {
    final p = await prefs;
    return p.getBool(_autoEnhanceKey) ?? true;
  }

  Future<void> setAutoEnhance(bool enabled) async {
    final p = await prefs;
    await p.setBool(_autoEnhanceKey, enabled);
  }

  Future<bool> getStorageStatsDismissed() async {
    final p = await prefs;
    return p.getBool(_storageStatsDismissedKey) ?? false;
  }

  Future<void> setStorageStatsDismissed(bool dismissed) async {
    final p = await prefs;
    await p.setBool(_storageStatsDismissedKey, dismissed);
  }
}
