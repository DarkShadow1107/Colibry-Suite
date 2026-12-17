import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const _themeIndexKey = 'theme_index';
  static const _themeModeKey = 'theme_mode';
  static const _use24hKey = 'use_24h';
  static const _holidayCountryKey = 'holiday_country';
  static const _showWeekNumbersKey = 'show_week_numbers';
  static const _showHolidaysKey = 'show_holidays';
  static const _calendarSelectedDateKey = 'calendar_selected_date';
  static const _calendarFocusedDateKey = 'calendar_focused_date';
  static const _calendarViewModeKey = 'calendar_view_mode';

  Future<int> getThemeIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_themeIndexKey) ?? 0;
  }

  Future<void> setThemeIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeIndexKey, index);
  }

  Future<String> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeModeKey) ?? 'dark';
  }

  Future<void> setThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode);
  }

  Future<bool> getUse24h() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_use24hKey) ?? false;
  }

  Future<void> setUse24h(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_use24hKey, v);
  }

  Future<String> getHolidayCountry() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_holidayCountryKey) ?? 'US';
  }

  Future<void> setHolidayCountry(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_holidayCountryKey, code);
  }

  Future<bool> getShowWeekNumbers() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_showWeekNumbersKey) ?? false;
  }

  Future<void> setShowWeekNumbers(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showWeekNumbersKey, v);
  }

  Future<bool> getShowHolidays() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_showHolidaysKey) ?? true;
  }

  Future<void> setShowHolidays(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showHolidaysKey, v);
  }

  Future<DateTime?> getCalendarSelectedDate() async {
    final prefs = await SharedPreferences.getInstance();
    return _parseDate(prefs.getString(_calendarSelectedDateKey));
  }

  Future<DateTime?> getCalendarFocusedDate() async {
    final prefs = await SharedPreferences.getInstance();
    return _parseDate(prefs.getString(_calendarFocusedDateKey));
  }

  Future<int?> getCalendarViewMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_calendarViewModeKey);
  }

  Future<void> saveCalendarState({
    required DateTime selectedDate,
    required DateTime focusedDate,
    required int viewMode,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_calendarSelectedDateKey, selectedDate.toIso8601String()),
      prefs.setString(_calendarFocusedDateKey, focusedDate.toIso8601String()),
      prefs.setInt(_calendarViewModeKey, viewMode),
    ]);
  }

  DateTime? _parseDate(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      return DateTime.parse(value);
    } catch (_) {
      return null;
    }
  }
}
