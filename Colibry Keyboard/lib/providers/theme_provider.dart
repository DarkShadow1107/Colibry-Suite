import 'dart:async';

import 'package:flutter/material.dart';

import '../models/keyboard_theme.dart';
import '../services/keyboard_platform.dart';
import '../ui/theme/keyboard_themes.dart';

class KeyboardThemeProvider extends ChangeNotifier {
  KeyboardThemeProvider()
    : _effectiveTheme = allKeyboardThemes[defaultThemeId]!;

  static const defaultThemeId = 'dark_clean';

  KeyboardThemeData _currentTheme = allKeyboardThemes[defaultThemeId]!;
  KeyboardThemeData _effectiveTheme;
  Color? _customAccent;
  double _gradientAngle = 135;
  bool _gradientsEnabled = true;
  bool _isLoading = false;
  Object? _error;
  bool _disposed = false;
  Future<void> _settingsQueue = Future<void>.value();
  Timer? _gradientSyncTimer;
  Completer<void>? _gradientSyncCompleter;
  bool _gradientAngleWritePending = false;
  bool _gradientEnabledWritePending = false;

  KeyboardThemeData get currentTheme => _effectiveTheme;
  List<KeyboardThemeData> get availableThemes =>
      List.unmodifiable(allKeyboardThemes.values);
  bool get isLoading => _isLoading;
  Object? get error => _error;
  double get gradientAngle => _gradientAngle;
  bool get gradientsEnabled => _gradientsEnabled;
  Color? get customAccent => _customAccent;

  Future<void> loadTheme() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final prefs = await KeyboardPlatform.getAllPreferences();
      final id = prefs['theme_id'] as String? ?? defaultThemeId;
      _currentTheme =
          allKeyboardThemes[id] ?? allKeyboardThemes[defaultThemeId]!;
      _customAccent = _parseColor(prefs['custom_accent']);
      _gradientAngle = ((prefs['gradient_angle'] as num?) ?? 135)
          .toDouble()
          .clamp(0, 360);
      _gradientsEnabled = prefs['gradient_enabled'] as bool? ?? true;
      _updateEffectiveTheme();
      await _syncTheme(currentTheme);
    } catch (error) {
      _error = error;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<bool> setTheme(String id) async {
    final selectedTheme = allKeyboardThemes[id];
    if (selectedTheme == null) return false;
    try {
      final effectiveTheme = selectedTheme.copyWith(
        accentColor: _customAccent,
        gradientAngle: _gradientAngle,
      );
      await Future.wait([
        KeyboardPlatform.setPreference('theme_id', id),
        _syncTheme(effectiveTheme),
      ]);
      _currentTheme = selectedTheme;
      _effectiveTheme = effectiveTheme;
      _error = null;
      _notify();
      return true;
    } catch (error) {
      _error = error;
      _notify();
      return false;
    }
  }

  Future<void> setGradientSettings({double? angle, bool? enabled}) {
    final nextAngle = (angle ?? _gradientAngle).clamp(0, 360).toDouble();
    final nextEnabled = enabled ?? _gradientsEnabled;
    if (nextAngle == _gradientAngle && nextEnabled == _gradientsEnabled) {
      return _gradientSyncCompleter?.future ?? Future<void>.value();
    }
    _gradientAngle = nextAngle;
    _gradientsEnabled = nextEnabled;
    _gradientAngleWritePending = _gradientAngleWritePending || angle != null;
    _gradientEnabledWritePending =
        _gradientEnabledWritePending || enabled != null;
    _updateEffectiveTheme();
    _notify();
    final completer = _gradientSyncCompleter ??= Completer<void>();
    _gradientSyncTimer?.cancel();
    _gradientSyncTimer = Timer(
      const Duration(milliseconds: 50),
      _flushGradientSettings,
    );
    return completer.future;
  }

  Future<void> setCustomAccent(Color? color) async {
    await KeyboardPlatform.setPreference(
      'custom_accent',
      color == null ? 'none' : _color(color),
    );
    _customAccent = color;
    _updateEffectiveTheme();
    await _syncTheme(currentTheme);
    _notify();
  }

  Future<void> _syncTheme(KeyboardThemeData theme) {
    return KeyboardPlatform.setThemeColors({
      'bg': _color(theme.keyboardBackground),
      'keyBg': _color(theme.keyBackground),
      'keyBgPressed': _color(theme.keyBackgroundPressed),
      'popupBg': _color(theme.keyPopupBackground),
      'popupText': _color(theme.keyPopupText),
      'keyBorder': _color(theme.keyBorder),
      'text': _color(theme.keyText),
      'suggestionText': _color(theme.suggestionText),
      'suggestBg': _color(theme.suggestionBackground),
      'accent': _color(theme.accentColor),
      'funcBg': _color(theme.functionKeyBackground),
      'funcText': _color(theme.functionKeyText),
      'gradientStart': _color(theme.resolvedGradientStart),
      'gradientEnd': _color(theme.resolvedGradientEnd),
      'gradientHighlight': _color(theme.resolvedGradientHighlight),
      'gradientHighlight2': _color(theme.resolvedGradientHighlightSecondary),
    });
  }

  void _flushGradientSettings() {
    _gradientSyncTimer = null;
    final completer = _gradientSyncCompleter;
    _gradientSyncCompleter = null;
    if (completer == null) return;

    final angle = _gradientAngle;
    final enabled = _gradientsEnabled;
    final writeAngle = _gradientAngleWritePending;
    final writeEnabled = _gradientEnabledWritePending;
    _gradientAngleWritePending = false;
    _gradientEnabledWritePending = false;
    final operation = _settingsQueue.then((_) async {
      await Future.wait([
        if (writeAngle)
          KeyboardPlatform.setPreference('gradient_angle', angle.round()),
        if (writeEnabled)
          KeyboardPlatform.setPreference('gradient_enabled', enabled),
      ]);
      await _syncTheme(currentTheme);
    });
    _settingsQueue = operation.then<void>((_) {}, onError: (_, _) {});
    unawaited(
      operation.then<void>(
        (_) {
          if (!completer.isCompleted) completer.complete();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!completer.isCompleted) {
            completer.completeError(error, stackTrace);
          }
        },
      ),
    );
  }

  void _updateEffectiveTheme() {
    _effectiveTheme = _currentTheme.copyWith(
      accentColor: _customAccent,
      gradientAngle: _gradientAngle,
    );
  }

  String _color(Color value) =>
      value.toARGB32().toRadixString(16).padLeft(8, '0');

  Color? _parseColor(Object? value) {
    if (value is! String || value == 'none') return null;
    final normalized = value.replaceFirst(RegExp(r'^(#|0x)'), '');
    if (normalized.length != 6 && normalized.length != 8) return null;
    final parsed = int.tryParse(normalized, radix: 16);
    if (parsed == null) return null;
    return Color(normalized.length == 6 ? 0xFF000000 | parsed : parsed);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _gradientSyncTimer?.cancel();
    _gradientSyncTimer = null;
    _gradientSyncCompleter?.complete();
    _gradientSyncCompleter = null;
    super.dispose();
  }
}
