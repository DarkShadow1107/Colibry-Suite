import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'colors.dart';

/// Shared, persisted theme state for the whole Zenith Suite.
///
/// Drop `ThemeController` into a `MultiProvider` (or wrap it with
/// `ChangeNotifierProvider`) and read the active [theme] / [themeIndex]
/// anywhere via `context.watch<ThemeController>()`.
class ThemeController extends ChangeNotifier {
  static const String _kThemeIndex = 'zenith_theme_index';
  static const String _kReduceMotion = 'zenith_reduce_motion';
  static const String _kUserAccent = 'zenith_user_accent';

  int _themeIndex = 0;
  bool _reduceMotion = false;
  Color? _userAccent;
  ZenithThemeColors? _effectivePalette;
  SharedPreferences? _prefs;
  final Future<SharedPreferences> Function() _preferencesLoader;

  ThemeController({Future<SharedPreferences> Function()? preferencesLoader})
    : _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  /// Global flag that lets every app disable heavy animation for
  /// accessibility / low-end devices (DESIGN_LANGUAGE.md §2.3 + Phase 2).
  bool get reduceMotion => _reduceMotion;

  int get themeIndex => _themeIndex;

  List<String> get themeNames => GlassColors.themeNames;

  ZenithThemeColors get rawTheme =>
      GlassColors.themeByName(GlassColors.themeNames[_safeThemeIndex]);

  int get _safeThemeIndex => clampZenithThemeIndex(_themeIndex);

  /// The effective theme, with an optional user accent applied.
  ZenithThemeColors get theme => _effectivePalette ??= _userAccent == null
      ? rawTheme
      : rawTheme.withUserAccent(_userAccent!);

  Color? get userAccent => _userAccent;

  Future<void> init() async {
    _effectivePalette = null;
    try {
      _prefs ??= await _preferencesLoader();
      final prefs = _prefs!;
      _themeIndex = clampZenithThemeIndex(prefs.getInt(_kThemeIndex) ?? 0);
      _reduceMotion = prefs.getBool(_kReduceMotion) ?? false;
      final accent = prefs.getInt(_kUserAccent);
      _userAccent = accent == null ? null : Color(accent);
    } catch (error) {
      debugPrint('[Zenith UI] Theme preferences unavailable: $error');
      _themeIndex = 0;
      _reduceMotion = false;
      _userAccent = null;
    }
    _effectivePalette = null;
    notifyListeners();
  }

  Future<void> setThemeIndex(int index) async {
    final safeIndex = clampZenithThemeIndex(index);
    if (safeIndex == _themeIndex) return;
    _themeIndex = safeIndex;
    _effectivePalette = null;
    try {
      _prefs ??= await _preferencesLoader();
      await _prefs!.setInt(_kThemeIndex, _themeIndex);
    } catch (error) {
      debugPrint('[Zenith UI] Could not persist theme: $error');
    }
    notifyListeners();
  }

  Future<void> setThemeByName(String name) async {
    final idx = GlassColors.themeNames.indexOf(name);
    if (idx >= 0) await setThemeIndex(idx);
  }

  Future<void> setReduceMotion(bool value) async {
    if (value == _reduceMotion) return;
    _reduceMotion = value;
    try {
      _prefs ??= await _preferencesLoader();
      await _prefs!.setBool(_kReduceMotion, value);
    } catch (error) {
      debugPrint('[Zenith UI] Could not persist motion preference: $error');
    }
    notifyListeners();
  }

  /// §6.13 inline color picker. Pass null to clear.
  Future<void> setUserAccent(Color? color) async {
    _userAccent = color;
    _effectivePalette = null;
    try {
      _prefs ??= await _preferencesLoader();
      if (color == null) {
        await _prefs!.remove(_kUserAccent);
      } else {
        await _prefs!.setInt(_kUserAccent, color.toARGB32());
      }
    } catch (error) {
      debugPrint('[Zenith UI] Could not persist accent: $error');
    }
    notifyListeners();
  }
}
