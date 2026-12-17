import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for persisting app settings like ringtone, images, etc.
class SettingsService {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  static const String _ringtoneKey = 'custom_ringtone_uri';
  static const String _ringtoneNameKey = 'custom_ringtone_name';
  static const String _vibrationKey = 'vibration_enabled';
  static const String _notificationStyleKey = 'notification_style';
  static const String _themeKey = 'theme_mode';
  static const String _permissionsRequestedKey = 'permissions_requested';
  static const String _notificationPromptShownKey = 'notification_prompt_shown';
  static const String _dndFavoritesKey = 'dnd_override_favorites';
  static const String _dndRepeatedKey = 'dnd_override_repeated';
  static const String _quietRingOnPickupKey = 'quiet_ring_on_pickup';
  static const String _pocketModeKey = 'pocket_mode';
  static const String _flipForSpeakerKey = 'flip_for_speaker';
  static const String _speedDialKey = 'speed_dial_assignments';
  static const List<String> speedDialKeys = <String>[
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
  ];
  static const Map<String, Map<String, String>> _defaultSpeedDials = {
    '2': {'name': 'Mom', 'number': '999888777'},
    '5': {'name': 'Work', 'number': '555123456'},
    '9': {'name': 'Pizza Hut', 'number': '444987654'},
  };
  static const MethodChannel _dialerChannel = MethodChannel(
    'com.colibry.phone/dialer',
  );

  SharedPreferences? _prefs;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    _initialized = true;
    await syncCallMotionSettingsToNative();
    debugPrint('SettingsService: Initialized');
  }

  // Ringtone settings
  Future<void> setRingtoneUri(String uri) async {
    await _ensureInitialized();
    await _prefs?.setString(_ringtoneKey, uri);
    debugPrint('SettingsService: Saved ringtone URI: $uri');
  }

  String? getRingtoneUri() {
    return _prefs?.getString(_ringtoneKey);
  }

  Future<void> setRingtoneName(String name) async {
    await _ensureInitialized();
    await _prefs?.setString(_ringtoneNameKey, name);
  }

  String? getRingtoneName() {
    return _prefs?.getString(_ringtoneNameKey);
  }

  Future<void> clearRingtone() async {
    await _ensureInitialized();
    await _prefs?.remove(_ringtoneKey);
    await _prefs?.remove(_ringtoneNameKey);
  }

  // Vibration settings
  Future<void> setVibrationEnabled(bool enabled) async {
    await _ensureInitialized();
    await _prefs?.setBool(_vibrationKey, enabled);
  }

  bool getVibrationEnabled() {
    return _prefs?.getBool(_vibrationKey) ?? true;
  }

  // Notification style (fullscreen vs heads-up)
  Future<void> setNotificationStyle(String style) async {
    await _ensureInitialized();
    await _prefs?.setString(_notificationStyleKey, style);
  }

  String getNotificationStyle() {
    return _prefs?.getString(_notificationStyleKey) ?? 'auto';
  }

  // Theme mode
  Future<void> setThemeMode(String mode) async {
    await _ensureInitialized();
    await _prefs?.setString(_themeKey, mode);
  }

  String getThemeMode() {
    return _prefs?.getString(_themeKey) ?? 'system';
  }

  // Permissions persistence
  bool getPermissionsRequested() {
    return _prefs?.getBool(_permissionsRequestedKey) ?? false;
  }

  Future<void> setPermissionsRequested(bool requested) async {
    await _ensureInitialized();
    await _prefs?.setBool(_permissionsRequestedKey, requested);
  }

  // Notification prompt tracking
  bool getNotificationPromptShown() {
    return _prefs?.getBool(_notificationPromptShownKey) ?? false;
  }

  Future<void> setNotificationPromptShown(bool shown) async {
    await _ensureInitialized();
    await _prefs?.setBool(_notificationPromptShownKey, shown);
  }

  // DND override for favorites
  bool getDndOverrideFavorites() {
    return _prefs?.getBool(_dndFavoritesKey) ?? false;
  }

  Future<void> setDndOverrideFavorites(bool value) async {
    await _ensureInitialized();
    await _prefs?.setBool(_dndFavoritesKey, value);
  }

  // DND override for repeated calls
  bool getDndOverrideRepeated() {
    return _prefs?.getBool(_dndRepeatedKey) ?? false;
  }

  Future<void> setDndOverrideRepeated(bool value) async {
    await _ensureInitialized();
    await _prefs?.setBool(_dndRepeatedKey, value);
  }

  bool getQuietRingOnPickup() {
    return _prefs?.getBool(_quietRingOnPickupKey) ?? false;
  }

  Future<void> setQuietRingOnPickup(bool enabled) async {
    await _ensureInitialized();
    await _prefs?.setBool(_quietRingOnPickupKey, enabled);
    await syncCallMotionSettingsToNative();
  }

  bool getPocketMode() {
    return _prefs?.getBool(_pocketModeKey) ?? false;
  }

  Future<void> setPocketMode(bool enabled) async {
    await _ensureInitialized();
    await _prefs?.setBool(_pocketModeKey, enabled);
    await syncCallMotionSettingsToNative();
  }

  bool getFlipForSpeaker() {
    return _prefs?.getBool(_flipForSpeakerKey) ?? false;
  }

  Future<void> setFlipForSpeaker(bool enabled) async {
    await _ensureInitialized();
    await _prefs?.setBool(_flipForSpeakerKey, enabled);
    await syncCallMotionSettingsToNative();
  }

  Map<String, Map<String, String>?> getSpeedDials() {
    final assignments = <String, Map<String, String>?>{
      for (final key in speedDialKeys)
        key:
            _defaultSpeedDials[key] == null
                ? null
                : Map<String, String>.from(_defaultSpeedDials[key]!),
    };
    final raw = _prefs?.getString(_speedDialKey);
    if (raw == null || raw.isEmpty) return assignments;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return assignments;
      for (final key in speedDialKeys) {
        if (!decoded.containsKey(key)) continue;
        final value = decoded[key];
        if (value is! Map) {
          assignments[key] = null;
          continue;
        }
        final name = value['name']?.toString().trim() ?? '';
        final number = value['number']?.toString().trim() ?? '';
        assignments[key] =
            name.isEmpty || number.isEmpty
                ? null
                : {'name': name, 'number': number};
      }
    } catch (_) {
      // Keep the safe defaults if stored speed-dial data is malformed.
    }
    return assignments;
  }

  Map<String, String>? getSpeedDial(String key) => getSpeedDials()[key];

  Future<void> setSpeedDial({
    required String key,
    required String name,
    required String number,
  }) async {
    if (!speedDialKeys.contains(key) ||
        name.trim().isEmpty ||
        number.trim().isEmpty) {
      return;
    }
    await _ensureInitialized();
    final assignments = getSpeedDials();
    assignments[key] = {'name': name.trim(), 'number': number.trim()};
    await _prefs?.setString(_speedDialKey, jsonEncode(assignments));
  }

  Future<void> clearSpeedDial(String key) async {
    if (!speedDialKeys.contains(key)) return;
    await _ensureInitialized();
    final assignments = getSpeedDials();
    assignments[key] = null;
    await _prefs?.setString(_speedDialKey, jsonEncode(assignments));
  }

  Future<void> syncCallMotionSettingsToNative() async {
    try {
      await _dialerChannel.invokeMethod('setCallMotionSettings', {
        'quietRingOnPickup': getQuietRingOnPickup(),
        'pocketMode': getPocketMode(),
        'flipForSpeaker': getFlipForSpeaker(),
      });
    } catch (e) {
      debugPrint('SettingsService: Failed to sync call motion settings: $e');
    }
  }

  Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await initialize();
    }
  }
}

// Global instance
final settingsService = SettingsService();
