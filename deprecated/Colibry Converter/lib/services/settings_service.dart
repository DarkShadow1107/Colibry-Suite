import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_format.dart';

class SettingsService extends ChangeNotifier {
  static const _formatKey = 'converter_format';
  static const _formatIdKey = 'converter_format_id';
  static const _outputFolderKey = 'converter_output_folder';
  static const _customOutputFolderKey = 'converter_custom_output_folder';
  static const _concurrentKey = 'converter_concurrent_downloads';
  static const _defaultQualityKey = 'converter_default_quality';
  static const _autoClearKey = 'converter_auto_clear_completed';
  static const _notificationsKey = 'converter_notifications';
  static const _themeKey = 'converter_theme';
  static const _historyKey = 'converter_history';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  AudioFormat _format = AudioFormat.aac256;
  String _outputFolder = 'App Documents';
  String _customOutputFolder = '';
  int _concurrentDownloads = 1;
  String _defaultQuality = 'High (256kbps)';
  bool _autoClearCompleted = false;
  bool _notifications = true;
  String _themeName = 'Midnight Aurora';

  AudioFormat get format => _format;
  String get outputFolder => _outputFolder;
  String get customOutputFolder => _customOutputFolder;
  int get concurrentDownloads => _concurrentDownloads;
  String get defaultQuality => _defaultQuality;
  bool get autoClearCompleted => _autoClearCompleted;
  bool get notifications => _notifications;
  String get themeName => _themeName;

  List<String> get outputFolderOptions => const [
    'App Documents',
    'External Storage',
    'Custom',
  ];

  List<String> get qualityOptions => const [
    'Low (128kbps)',
    'Medium (192kbps)',
    'High (256kbps)',
    'Lossless',
  ];

  Future<void> load() async {
    final p = await prefs;
    AudioFormat? savedFormat = audioFormatFromId(p.getString(_formatIdKey));
    if (savedFormat == null) {
      // Older releases stored the enum index. Read it once, then use the
      // stable ID for all future writes so enum ordering cannot change data.
      final legacyValue = p.get(_formatKey);
      if (legacyValue is int) {
        savedFormat = _legacyFormatFromIndex(legacyValue);
      } else if (legacyValue is String) {
        savedFormat = audioFormatFromId(legacyValue);
      }
    }
    if (savedFormat != null) {
      _format = savedFormat;
      if (p.getString(_formatIdKey) != _format.id) {
        await p.setString(_formatIdKey, _format.id);
      }
    }
    final savedOutputFolder = p.getString(_outputFolderKey);
    if (savedOutputFolder != null &&
        outputFolderOptions.contains(savedOutputFolder)) {
      _outputFolder = savedOutputFolder;
    }
    _customOutputFolder = p.getString(_customOutputFolderKey) ?? '';
    _concurrentDownloads = (p.getInt(_concurrentKey) ?? _concurrentDownloads)
        .clamp(1, 4)
        .toInt();
    final savedQuality = p.getString(_defaultQualityKey);
    if (savedQuality != null && qualityOptions.contains(savedQuality)) {
      _defaultQuality = savedQuality;
    }
    _autoClearCompleted = p.getBool(_autoClearKey) ?? _autoClearCompleted;
    _notifications = p.getBool(_notificationsKey) ?? _notifications;
    _themeName = p.getString(_themeKey) ?? _themeName;
    notifyListeners();
  }

  AudioFormat? _legacyFormatFromIndex(int index) {
    switch (index) {
      case 0:
        return AudioFormat.aac256;
      case 1:
        return AudioFormat.mp3V0;
      case 2:
        return AudioFormat.mp3Cbr320;
      case 3:
        return AudioFormat.flac;
      case 4:
        return AudioFormat.wav;
      case 5:
        return AudioFormat.ogg;
      case 6:
        return AudioFormat.opus;
      default:
        return null;
    }
  }

  Future<void> setFormat(AudioFormat f) async {
    _format = f;
    final p = await prefs;
    await p.setString(_formatIdKey, f.id);
    notifyListeners();
  }

  Future<void> setOutputFolder(String folder) async {
    _outputFolder = folder;
    final p = await prefs;
    await p.setString(_outputFolderKey, folder);
    notifyListeners();
  }

  Future<void> setCustomOutputFolder(String folder) async {
    _customOutputFolder = folder.trim();
    final p = await prefs;
    await p.setString(_customOutputFolderKey, _customOutputFolder);
    notifyListeners();
  }

  Future<void> setConcurrentDownloads(int count) async {
    _concurrentDownloads = count.clamp(1, 4).toInt();
    final p = await prefs;
    await p.setInt(_concurrentKey, _concurrentDownloads);
    notifyListeners();
  }

  Future<void> setDefaultQuality(String quality) async {
    _defaultQuality = quality;
    final p = await prefs;
    await p.setString(_defaultQualityKey, quality);
    notifyListeners();
  }

  Future<void> setAutoClearCompleted(bool v) async {
    _autoClearCompleted = v;
    final p = await prefs;
    await p.setBool(_autoClearKey, v);
    notifyListeners();
  }

  Future<void> setNotifications(bool v) async {
    _notifications = v;
    final p = await prefs;
    await p.setBool(_notificationsKey, v);
    notifyListeners();
  }

  Future<void> setThemeName(String name) async {
    _themeName = name;
    final p = await prefs;
    await p.setString(_themeKey, name);
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> loadHistory() async {
    try {
      final p = await prefs;
      final raw = p.getString(_historyKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .take(100)
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList(growable: false);
    } catch (error) {
      debugPrint('Error loading conversion history: $error');
      return [];
    }
  }

  Future<void> saveHistory(List<Map<String, dynamic>> entries) async {
    try {
      final p = await prefs;
      await p.setString(_historyKey, jsonEncode(entries.take(100).toList()));
    } catch (error) {
      debugPrint('Error saving conversion history: $error');
    }
  }
}
