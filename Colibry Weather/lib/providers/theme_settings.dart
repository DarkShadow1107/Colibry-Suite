import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ZenithThemeType {
  midnightAurora,
  emeraldAbyss,
  solarFlare,
  cyberpunkNeon,
  nothing
}

enum BrightnessMode { dark, light, system }

enum WiperSpeed { slow, normal, fast }

enum WiperFrequency { off, intermittent, continuous1, continuous2, continuous3 }

class ZenithThemeColors {
  final Color background;
  final Color backgroundCard;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  const ZenithThemeColors({
    required this.background,
    required this.backgroundCard,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  bool get isNothing => background == const Color(0xFF000000);

  LinearGradient? gradientPrimaryToSecondary() {
    if (isNothing) return null;
    return LinearGradient(colors: [primary, secondary]);
  }

  LinearGradient? gradientAllAccents() {
    if (isNothing) return null;
    return LinearGradient(colors: [primary, secondary, tertiary]);
  }
}

const Map<ZenithThemeType, ZenithThemeColors> darkThemes = {
  ZenithThemeType.midnightAurora: ZenithThemeColors(
    background: Color(0xFF0F071D),
    backgroundCard: Color(0xFF160D25),
    primary: Color(0xFF8A2BE2),
    secondary: Color(0xFF00FFE0),
    tertiary: Color(0xFFFF2E93),
  ),
  ZenithThemeType.emeraldAbyss: ZenithThemeColors(
    background: Color(0xFF041812),
    backgroundCard: Color(0xFF08261E),
    primary: Color(0xFF00A86B),
    secondary: Color(0xFF00FF88),
    tertiary: Color(0xFF80FF00),
  ),
  ZenithThemeType.solarFlare: ZenithThemeColors(
    background: Color(0xFF1B0700),
    backgroundCard: Color(0xFF260D04),
    primary: Color(0xFFD43F00),
    secondary: Color(0xFFFFA500),
    tertiary: Color(0xFFFFCC00),
  ),
  ZenithThemeType.cyberpunkNeon: ZenithThemeColors(
    background: Color(0xFF120216),
    backgroundCard: Color(0xFF1E0424),
    primary: Color(0xFFFF007F),
    secondary: Color(0xFF00FFE0),
    tertiary: Color(0xFFFFFF00),
  ),
  ZenithThemeType.nothing: ZenithThemeColors(
    background: Color(0xFF000000),
    backgroundCard: Color(0xFF0A0A0A),
    primary: Color(0xFFFF0000),
    secondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF666666),
  ),
};

const Map<ZenithThemeType, ZenithThemeColors> lightThemes = {
  ZenithThemeType.midnightAurora: ZenithThemeColors(
    background: Color(0xFFF5F0EB),
    backgroundCard: Color(0xFFFFFFFF),
    primary: Color(0xFF7C2AE0),
    secondary: Color(0xFF00BFA5),
    tertiary: Color(0xFFE91E8A),
  ),
  ZenithThemeType.emeraldAbyss: ZenithThemeColors(
    background: Color(0xFFE8F5E9),
    backgroundCard: Color(0xFFFFFFFF),
    primary: Color(0xFF00895A),
    secondary: Color(0xFF00C853),
    tertiary: Color(0xFF69F03A),
  ),
  ZenithThemeType.solarFlare: ZenithThemeColors(
    background: Color(0xFFFFF3E0),
    backgroundCard: Color(0xFFFFFFFF),
    primary: Color(0xFFBF360C),
    secondary: Color(0xFFFF8F00),
    tertiary: Color(0xFFFFC400),
  ),
  ZenithThemeType.cyberpunkNeon: ZenithThemeColors(
    background: Color(0xFFFCE4EC),
    backgroundCard: Color(0xFFFFFFFF),
    primary: Color(0xFFD5006D),
    secondary: Color(0xFF00BFA5),
    tertiary: Color(0xFFFFD600),
  ),
  ZenithThemeType.nothing: ZenithThemeColors(
    background: Color(0xFFFFFFFF),
    backgroundCard: Color(0xFFF5F5F5),
    primary: Color(0xFFD32F2F),
    secondary: Color(0xFF212121),
    tertiary: Color(0xFF757575),
  ),
};

class ThemeSettings extends ChangeNotifier {
  ZenithThemeType _currentThemeType = ZenithThemeType.midnightAurora;
  bool _reduceMotion = false;
  BrightnessMode _brightnessMode = BrightnessMode.dark;
  bool _enable3d = true;
  bool _showWiper = true;
  WiperSpeed _wiperSpeed = WiperSpeed.normal;
  WiperFrequency _wiperFreq = WiperFrequency.continuous1;

  ZenithThemeType get currentThemeType => _currentThemeType;
  bool get reduceMotion => _reduceMotion;
  BrightnessMode get brightnessMode => _brightnessMode;
  bool get enable3d => _enable3d;
  bool get showWiper => _showWiper;
  WiperSpeed get wiperSpeed => _wiperSpeed;
  WiperFrequency get wiperFreq => _wiperFreq;

  bool get isDark => _effectiveBrightness == Brightness.dark;
  bool get isLight => _effectiveBrightness == Brightness.light;

  Brightness get _effectiveBrightness {
    if (_brightnessMode == BrightnessMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
    return _brightnessMode == BrightnessMode.light
        ? Brightness.light
        : Brightness.dark;
  }

  ZenithThemeColors get colors {
    final theme = _brightnessMode == BrightnessMode.light ||
            (_brightnessMode == BrightnessMode.system &&
                WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                    Brightness.light)
        ? lightThemes[_currentThemeType]!
        : darkThemes[_currentThemeType]!;
    return theme;
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final t = prefs.getInt('zenith_theme_type');
      if (t != null && t >= 0 && t < ZenithThemeType.values.length) {
        _currentThemeType = ZenithThemeType.values[t];
      }
      _reduceMotion = prefs.getBool('zenith_reduce_motion') ?? false;
      final b = prefs.getInt('zenith_brightness_mode');
      if (b != null && b >= 0 && b < BrightnessMode.values.length) {
        _brightnessMode = BrightnessMode.values[b];
      }
      _enable3d = prefs.getBool('zenith_3d_mode') ?? true;
      _showWiper = prefs.getBool('zenith_show_wiper') ?? true;
      final ws = prefs.getInt('zenith_wiper_speed');
      if (ws != null && ws >= 0 && ws < WiperSpeed.values.length) {
        _wiperSpeed = WiperSpeed.values[ws];
      }
      final wf = prefs.getInt('zenith_wiper_freq');
      if (wf != null && wf >= 0 && wf < WiperFrequency.values.length) {
        _wiperFreq = WiperFrequency.values[wf];
      }
    } catch (_) {}
    notifyListeners();
  }

  void setTheme(ZenithThemeType type) {
    _currentThemeType = type;
    _persistThemeType(type.index);
    notifyListeners();
  }

  void setBrightnessMode(BrightnessMode mode) {
    if (_brightnessMode != mode) {
      _brightnessMode = mode;
      _persistBrightnessMode(mode.index);
      notifyListeners();
    }
  }

  void setReduceMotion(bool value) {
    if (_reduceMotion != value) {
      _reduceMotion = value;
      _persistReduceMotion(value);
      notifyListeners();
    }
  }

  void setEnable3d(bool value) {
    if (_enable3d != value) {
      _enable3d = value;
      _persistEnable3d(value);
      notifyListeners();
    }
  }

  void setShowWiper(bool value) {
    if (_showWiper != value) {
      _showWiper = value;
      _persistShowWiper(value);
      notifyListeners();
    }
  }

  void setWiperSpeed(WiperSpeed speed) {
    if (_wiperSpeed != speed) {
      _wiperSpeed = speed;
      _persistWiperSpeed(speed.index);
      notifyListeners();
    }
  }

  void setWiperFreq(WiperFrequency freq) {
    if (_wiperFreq != freq) {
      _wiperFreq = freq;
      _persistWiperFreq(freq.index);
      notifyListeners();
    }
  }

  Future<void> _persistThemeType(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('zenith_theme_type', index);
    } catch (_) {}
  }

  Future<void> _persistReduceMotion(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('zenith_reduce_motion', value);
    } catch (_) {}
  }

  Future<void> _persistBrightnessMode(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('zenith_brightness_mode', index);
    } catch (_) {}
  }

  Future<void> _persistShowWiper(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('zenith_show_wiper', value);
    } catch (_) {}
  }

  Future<void> _persistEnable3d(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('zenith_3d_mode', value);
    } catch (_) {}
  }

  Future<void> _persistWiperSpeed(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('zenith_wiper_speed', index);
    } catch (_) {}
  }

  Future<void> _persistWiperFreq(int index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('zenith_wiper_freq', index);
    } catch (_) {}
  }

  void setThemeByIndex(int index) {
    const types = ZenithThemeType.values;
    if (index >= 0 && index < types.length) {
      _currentThemeType = types[index];
      notifyListeners();
    }
  }

  static ZenithThemeType fromIndex(int index) {
    const types = ZenithThemeType.values;
    if (index >= 0 && index < types.length) return types[index];
    return ZenithThemeType.midnightAurora;
  }
}
