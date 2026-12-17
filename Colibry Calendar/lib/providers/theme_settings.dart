import 'package:flutter/material.dart';
import '../ui/theme/colors.dart';
import '../services/settings_service.dart';

class ThemeSettings extends ChangeNotifier {
  final SettingsService _settingsService = SettingsService();
  int _themeIndex = 0;
  ThemeMode _themeMode = ThemeMode.dark;
  String _holidayCountry = 'US';
  bool _showWeekNumbers = false;
  bool _showHolidays = true;
  bool _use24h = false;
  Future<void> _saveQueue = Future<void>.value();

  int get themeIndex => _themeIndex;
  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  String get holidayCountry => _holidayCountry;
  bool get showWeekNumbers => _showWeekNumbers;
  bool get showHolidays => _showHolidays;
  bool get use24h => _use24h;

  ZenithThemeColors get currentTheme => ZenithThemeColors.themes[_themeIndex];
  String get currentThemeName => ZenithThemeColors.themeNames[_themeIndex];

  Future<void> loadSettings() async {
    try {
      _themeIndex = (await _settingsService.getThemeIndex())
          .clamp(0, ZenithThemeColors.themes.length - 1)
          .toInt();
      final mode = await _settingsService.getThemeMode();
      _themeMode = mode == 'light' ? ThemeMode.light : ThemeMode.dark;
      _holidayCountry = await _settingsService.getHolidayCountry();
      _showWeekNumbers = await _settingsService.getShowWeekNumbers();
      _showHolidays = await _settingsService.getShowHolidays();
      _use24h = await _settingsService.getUse24h();
    } catch (error) {
      debugPrint('Calendar settings could not be restored: $error');
    }
    notifyListeners();
  }

  Future<void> setTheme(int index) async {
    if (index < 0 || index >= ZenithThemeColors.themes.length) return;
    if (_themeIndex == index) return;
    _themeIndex = index;
    notifyListeners();
    await _queueSave(() => _settingsService.setThemeIndex(index));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _queueSave(
      () => _settingsService.setThemeMode(
        mode == ThemeMode.light ? 'light' : 'dark',
      ),
    );
  }

  Future<void> setHolidayCountry(String code) async {
    if (_holidayCountry == code) return;
    _holidayCountry = code;
    notifyListeners();
    await _queueSave(() => _settingsService.setHolidayCountry(code));
  }

  Future<void> setShowWeekNumbers(bool v) async {
    if (_showWeekNumbers == v) return;
    _showWeekNumbers = v;
    notifyListeners();
    await _queueSave(() => _settingsService.setShowWeekNumbers(v));
  }

  Future<void> setShowHolidays(bool v) async {
    if (_showHolidays == v) return;
    _showHolidays = v;
    notifyListeners();
    await _queueSave(() => _settingsService.setShowHolidays(v));
  }

  Future<void> setUse24h(bool v) async {
    if (_use24h == v) return;
    _use24h = v;
    notifyListeners();
    await _queueSave(() => _settingsService.setUse24h(v));
  }

  Future<void> _queueSave(Future<void> Function() operation) {
    _saveQueue = _saveQueue.then((_) async {
      try {
        await operation();
      } catch (error) {
        debugPrint('Calendar setting could not be saved: $error');
      }
    });
    return _saveQueue;
  }
}
