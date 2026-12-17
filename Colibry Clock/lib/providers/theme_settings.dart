import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/theme/app_theme.dart';

class ThemeSettings extends ChangeNotifier {
  static const _themeIndexKey = 'themeIndex';
  static const _themeIdKey = 'themeId';
  static const _use24hKey = 'use24hFormat';
  static const _snoozeDurationKey = 'snoozeDuration';
  static const _vibrationKey = 'vibrationEnabled';
  static const _clockFaceKey = 'clockFaceStyle';
  static const _dateFormatKey = 'dateFormatIndex';

  static const _defaultThemeIndex = 0;
  static const _defaultSnoozeDuration = 5;
  static const _defaultClockFaceStyle = 'classic';
  static const _supportedClockFaceStyles = {'classic', 'minimal', 'bold'};

  int _themeIndex = 0;
  bool _use24hFormat = false;
  int _snoozeDuration = 5;
  bool _vibrationEnabled = true;
  String _clockFaceStyle = 'classic';
  int _dateFormatIndex = 0;

  late final Future<void> _loadFuture;
  SharedPreferences? _preferencesInstance;
  Future<void> _writeQueue = Future<void>.value();
  final Set<String> _locallyChangedKeys = <String>{};
  bool _isLoaded = false;
  bool _isDisposed = false;
  Object? _lastPersistenceError;

  int get themeIndex => _themeIndex;
  bool get use24hFormat => _use24hFormat;
  int get snoozeDuration => _snoozeDuration;
  bool get vibrationEnabled => _vibrationEnabled;
  String get clockFaceStyle => _clockFaceStyle;
  int get dateFormatIndex => _dateFormatIndex;
  bool get isLoaded => _isLoaded;
  bool get hasPersistenceError => _lastPersistenceError != null;

  ZenithThemeColors get currentTheme =>
      ZenithThemeColors.all[_safeThemeIndex(_themeIndex)];
  String get currentThemeName =>
      ZenithThemeColors.names[_safeThemeIndex(_themeIndex)];

  ThemeSettings() {
    _loadFuture = _load();
  }

  Future<void> get ready => _loadFuture;

  Future<void> _load() async {
    try {
      final prefs = await _getPreferences();

      // A user can change a setting before SharedPreferences finishes
      // loading. Do not let the late load overwrite that newer in-memory
      // value.
      if (!_locallyChangedKeys.contains(_themeIndexKey)) {
        _themeIndex = _readThemeIndex(prefs);
      }
      if (!_locallyChangedKeys.contains(_use24hKey)) {
        _use24hFormat = _readBool(prefs, _use24hKey) ?? false;
      }
      if (!_locallyChangedKeys.contains(_snoozeDurationKey)) {
        _snoozeDuration = _clampInt(
          _readInt(prefs, _snoozeDurationKey) ?? _defaultSnoozeDuration,
          1,
          30,
        );
      }
      if (!_locallyChangedKeys.contains(_vibrationKey)) {
        _vibrationEnabled = _readBool(prefs, _vibrationKey) ?? true;
      }
      if (!_locallyChangedKeys.contains(_clockFaceKey)) {
        final savedStyle = _readString(prefs, _clockFaceKey);
        _clockFaceStyle = _supportedClockFaceStyles.contains(savedStyle)
            ? savedStyle!
            : _defaultClockFaceStyle;
      }
      if (!_locallyChangedKeys.contains(_dateFormatKey)) {
        _dateFormatIndex =
            _clampInt(_readInt(prefs, _dateFormatKey) ?? 0, 0, 3);
      }
    } catch (error, stackTrace) {
      _recordPersistenceError('load settings', error, stackTrace);
    } finally {
      _isLoaded = true;
      _notifyListeners();
    }
  }

  Future<void> setTheme(int index) async {
    if (index < 0 || index >= ZenithThemeColors.all.length) return;
    if (_isDisposed) return;
    _themeIndex = index;
    _locallyChangedKeys.add(_themeIndexKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setInt(_themeIndexKey, index) ||
          !await prefs.setString(_themeIdKey, ZenithThemeColors.ids[index])) {
        throw StateError('SharedPreferences rejected theme selection');
      }
    });
  }

  Future<void> setUse24hFormat(bool v) async {
    if (_isDisposed) return;
    _use24hFormat = v;
    _locallyChangedKeys.add(_use24hKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setBool(_use24hKey, v)) {
        throw StateError('SharedPreferences rejected time format');
      }
    });
  }

  Future<void> setSnoozeDuration(int minutes) async {
    if (_isDisposed) return;
    _snoozeDuration = _clampInt(minutes, 1, 30);
    _locallyChangedKeys.add(_snoozeDurationKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setInt(_snoozeDurationKey, _snoozeDuration)) {
        throw StateError('SharedPreferences rejected snooze duration');
      }
    });
  }

  Future<void> setVibrationEnabled(bool v) async {
    if (_isDisposed) return;
    _vibrationEnabled = v;
    _locallyChangedKeys.add(_vibrationKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setBool(_vibrationKey, v)) {
        throw StateError('SharedPreferences rejected vibration setting');
      }
    });
  }

  Future<void> setClockFaceStyle(String style) async {
    if (_isDisposed || !_supportedClockFaceStyles.contains(style)) return;
    _clockFaceStyle = style;
    _locallyChangedKeys.add(_clockFaceKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setString(_clockFaceKey, style)) {
        throw StateError('SharedPreferences rejected clock face');
      }
    });
  }

  Future<void> setDateFormatIndex(int index) async {
    if (_isDisposed) return;
    _dateFormatIndex = _clampInt(index, 0, 3);
    _locallyChangedKeys.add(_dateFormatKey);
    _notifyListeners();
    await _enqueueWrite((prefs) async {
      if (!await prefs.setInt(_dateFormatKey, _dateFormatIndex)) {
        throw StateError('SharedPreferences rejected date format');
      }
    });
  }

  Future<SharedPreferences> _getPreferences() async {
    return _preferencesInstance ??= await SharedPreferences.getInstance();
  }

  Future<void> _enqueueWrite(
    Future<void> Function(SharedPreferences prefs) write,
  ) {
    final next = _writeQueue.then((_) async {
      try {
        final prefs = await _getPreferences();
        await write(prefs);
      } catch (error, stackTrace) {
        _recordPersistenceError('save settings', error, stackTrace);
      }
    });
    _writeQueue = next;
    return next;
  }

  int _readThemeIndex(SharedPreferences prefs) {
    final savedId = _readString(prefs, _themeIdKey);
    if (savedId != null) {
      final savedIndex = ZenithThemeColors.ids.indexOf(savedId);
      if (savedIndex >= 0 && savedIndex < ZenithThemeColors.all.length) {
        return savedIndex;
      }
    }
    return _safeThemeIndex(
        _readInt(prefs, _themeIndexKey) ?? _defaultThemeIndex);
  }

  dynamic _readValue(SharedPreferences prefs, String key) {
    try {
      return prefs.get(key);
    } catch (_) {
      return null;
    }
  }

  String? _readString(SharedPreferences prefs, String key) {
    final value = _readValue(prefs, key);
    return value is String ? value : null;
  }

  int? _readInt(SharedPreferences prefs, String key) {
    final value = _readValue(prefs, key);
    return value is int ? value : null;
  }

  bool? _readBool(SharedPreferences prefs, String key) {
    final value = _readValue(prefs, key);
    return value is bool ? value : null;
  }

  int _safeThemeIndex(int index) => _clampInt(
        index,
        0,
        ZenithThemeColors.all.length - 1,
      );

  int _clampInt(int value, int min, int max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  void _recordPersistenceError(
    String operation,
    Object error,
    StackTrace stackTrace,
  ) {
    _lastPersistenceError = error;
    debugPrint('Clock could not $operation: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
