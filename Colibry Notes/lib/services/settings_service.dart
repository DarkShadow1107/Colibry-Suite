import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class SettingsService {
  static const _themeKey = 'zenith_notes_theme';
  static const _viewModeKey = 'zenith_notes_view_mode';
  static const _sortModeKey = 'zenith_notes_sort_mode';
  static const _defaultFolderKey = 'zenith_notes_default_folder';
  static const _sortAscendingKey = 'zenith_notes_sort_ascending';
  static const _editorFontSizeKey = 'zenith_notes_editor_font_size';
  static const _autoSaveIntervalKey = 'zenith_notes_auto_save_interval';
  static const _autoSaveEnabledKey = 'zenith_notes_auto_save_enabled';
  static const _notesKey = 'zenith_notes_data';
  static const _foldersKey = 'zenith_notes_folders';
  static const _labelsKey = 'zenith_notes_labels';
  static const _pageSizeKey = 'zenith_notes_page_size';
  static const _wordGoalKey = 'zenith_notes_default_word_goal';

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
    return p.getString(_viewModeKey) ?? 'list';
  }

  Future<void> setViewMode(String mode) async {
    final p = await prefs;
    await p.setString(_viewModeKey, mode);
  }

  Future<String> getSortMode() async {
    final p = await prefs;
    return p.getString(_sortModeKey) ?? 'dateModified';
  }

  Future<void> setSortMode(String mode) async {
    final p = await prefs;
    await p.setString(_sortModeKey, mode);
  }

  Future<String> getDefaultFolder() async {
    final p = await prefs;
    return p.getString(_defaultFolderKey) ?? '';
  }

  Future<void> setDefaultFolder(String folderId) async {
    final p = await prefs;
    await p.setString(_defaultFolderKey, folderId);
  }

  Future<bool> getSortAscending() async {
    final p = await prefs;
    return p.getBool(_sortAscendingKey) ?? false;
  }

  Future<void> setSortAscending(bool ascending) async {
    final p = await prefs;
    await p.setBool(_sortAscendingKey, ascending);
  }

  Future<double> getEditorFontSize() async {
    final p = await prefs;
    return p.getDouble(_editorFontSizeKey) ?? 16.0;
  }

  /// Synchronous read of the editor font size for use in [initState]
  /// (avoids an async gap before the first frame).
  double getEditorFontSizeSync() {
    final p = _prefs;
    if (p == null) return 16.0;
    return p.getDouble(_editorFontSizeKey) ?? 16.0;
  }

  Future<void> setEditorFontSize(double size) async {
    final p = await prefs;
    await p.setDouble(_editorFontSizeKey, size);
  }

  Future<int> getAutoSaveInterval() async {
    final p = await prefs;
    return p.getInt(_autoSaveIntervalKey) ?? 5;
  }

  Future<void> setAutoSaveInterval(int seconds) async {
    final p = await prefs;
    await p.setInt(_autoSaveIntervalKey, seconds);
  }

  Future<bool> getAutoSaveEnabled() async {
    final p = await prefs;
    return p.getBool(_autoSaveEnabledKey) ?? true;
  }

  Future<void> setAutoSaveEnabled(bool enabled) async {
    final p = await prefs;
    await p.setBool(_autoSaveEnabledKey, enabled);
  }

  Future<int> getPageSize() async {
    final p = await prefs;
    return p.getInt(_pageSizeKey) ?? 50;
  }

  Future<void> setPageSize(int size) async {
    final p = await prefs;
    await p.setInt(_pageSizeKey, size);
  }

  Future<int> getDefaultWordGoal() async {
    final p = await prefs;
    return p.getInt(_wordGoalKey) ?? 0;
  }

  Future<void> setDefaultWordGoal(int goal) async {
    final p = await prefs;
    await p.setInt(_wordGoalKey, goal);
  }

  Future<List<Map<String, dynamic>>> getNotes() async {
    final p = await prefs;
    final raw = p.getString(_notesKey);
    if (raw == null || raw.isEmpty || raw.length > 64 * 1024 * 1024) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .take(10000)
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
    } catch (e) {
      debugPrint('Error loading notes: $e');
      return [];
    }
  }

  Future<void> saveNotes(List<Map<String, dynamic>> notes) async {
    final p = await prefs;
    await p.setString(_notesKey, json.encode(notes));
  }

  Future<void> clearNotes() async {
    final p = await prefs;
    await p.remove(_notesKey);
  }

  Future<void> clearFolders() async {
    final p = await prefs;
    await p.remove(_foldersKey);
  }

  Future<List<Map<String, dynamic>>> getFolders() async {
    final p = await prefs;
    final raw = p.getString(_foldersKey);
    if (raw == null || raw.isEmpty || raw.length > 8 * 1024 * 1024) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .take(5000)
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
    } catch (e) {
      debugPrint('Error loading folders: $e');
      return [];
    }
  }

  Future<void> saveFolders(List<Map<String, dynamic>> folders) async {
    final p = await prefs;
    await p.setString(_foldersKey, json.encode(folders));
  }

  Future<List<String>> getLabels() async {
    final p = await prefs;
    final raw = p.getString(_labelsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List<dynamic>;
      return list.whereType<String>().take(1000).toList();
    } catch (e) {
      debugPrint('Error loading labels: $e');
      return [];
    }
  }

  Future<void> saveLabels(List<String> labels) async {
    final p = await prefs;
    await p.setString(_labelsKey, json.encode(labels));
  }

  Future<String> exportBackup() async {
    final notes = await getNotes();
    final folders = await getFolders();
    final labels = await getLabels();
    final backup = {
      'notes': notes,
      'folders': folders,
      'labels': labels,
      'exportedAt': DateTime.now().toIso8601String(),
    };
    return json.encode(backup);
  }

  Future<bool> importBackup(String jsonStr) async {
    try {
      final data = json.decode(jsonStr) as Map<String, dynamic>;
      final p = await prefs;
      if (data.containsKey('notes')) {
        await p.setString(_notesKey, json.encode(data['notes']));
      }
      if (data.containsKey('folders')) {
        await p.setString(_foldersKey, json.encode(data['folders']));
      }
      if (data.containsKey('labels')) {
        await p.setString(_labelsKey, json.encode(data['labels']));
      }
      return true;
    } catch (e) {
      debugPrint('Error importing backup: $e');
      return false;
    }
  }
}
