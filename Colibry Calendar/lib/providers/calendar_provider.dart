import 'package:flutter/material.dart';
import '../models/calendar_view_mode.dart';
import '../services/settings_service.dart';

class CalendarProvider extends ChangeNotifier {
  static final DateTime firstSupportedDate = DateTime(2020, 1, 1);
  static final DateTime lastSupportedDate = DateTime(2035, 12, 31);

  final SettingsService _settingsService;
  Future<void> _stateSaveQueue = Future<void>.value();

  DateTime _selectedDate = _today();
  DateTime _focusedDate = _today();
  CalendarViewMode _viewMode = CalendarViewMode.month;

  CalendarProvider({SettingsService? settingsService})
      : _settingsService = settingsService ?? SettingsService();

  DateTime get selectedDate => _selectedDate;
  DateTime get focusedDate => _focusedDate;
  CalendarViewMode get viewMode => _viewMode;

  Future<void> loadState() async {
    try {
      final savedSelectedDate =
          await _settingsService.getCalendarSelectedDate();
      final savedFocusedDate = await _settingsService.getCalendarFocusedDate();
      final savedViewMode = await _settingsService.getCalendarViewMode();

      _selectedDate = _clampDate(savedSelectedDate ?? _selectedDate);
      _focusedDate = _clampDate(savedFocusedDate ?? _focusedDate);
      if (savedViewMode != null &&
          savedViewMode >= 0 &&
          savedViewMode < CalendarViewMode.values.length) {
        _viewMode = CalendarViewMode.values[savedViewMode];
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Calendar state could not be restored: $error');
    }
  }

  void setSelectedDate(DateTime date) {
    final normalized = _clampDate(date);
    if (_sameDay(_selectedDate, normalized)) return;
    _selectedDate = normalized;
    notifyListeners();
    _queueSave();
  }

  void setFocusedDate(DateTime date) {
    final normalized = _clampDate(date);
    if (_sameDay(_focusedDate, normalized)) return;
    _focusedDate = normalized;
    notifyListeners();
    _queueSave();
  }

  void setViewMode(CalendarViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
    _queueSave();
  }

  void goToToday() {
    final today = _clampDate(_today());
    _updateDates(selected: today, focused: today);
  }

  void goToMonth(int year, int month) {
    _updateDates(focused: _clampDate(DateTime(year, month, 1)));
  }

  void goToNextMonth() {
    final next = DateTime(_focusedDate.year, _focusedDate.month + 1, 1);
    _updateDates(selected: _clampDate(next), focused: _clampDate(next));
  }

  void goToPreviousMonth() {
    final prev = DateTime(_focusedDate.year, _focusedDate.month - 1, 1);
    _updateDates(selected: _clampDate(prev), focused: _clampDate(prev));
  }

  void goToNextWeek() {
    final next =
        DateTime(_focusedDate.year, _focusedDate.month, _focusedDate.day + 7);
    _updateDates(selected: _clampDate(next), focused: _clampDate(next));
  }

  void goToPreviousWeek() {
    final prev =
        DateTime(_focusedDate.year, _focusedDate.month, _focusedDate.day - 7);
    _updateDates(selected: _clampDate(prev), focused: _clampDate(prev));
  }

  void goToNextDay() {
    final next =
        DateTime(_focusedDate.year, _focusedDate.month, _focusedDate.day + 1);
    _updateDates(selected: _clampDate(next), focused: _clampDate(next));
  }

  void goToPreviousDay() {
    final prev =
        DateTime(_focusedDate.year, _focusedDate.month, _focusedDate.day - 1);
    _updateDates(selected: _clampDate(prev), focused: _clampDate(prev));
  }

  void _updateDates({DateTime? selected, DateTime? focused}) {
    final nextSelected =
        selected == null ? _selectedDate : _clampDate(selected);
    final nextFocused = focused == null ? _focusedDate : _clampDate(focused);
    final changed = !_sameDay(_selectedDate, nextSelected) ||
        !_sameDay(_focusedDate, nextFocused);
    if (!changed) return;
    _selectedDate = nextSelected;
    _focusedDate = nextFocused;
    notifyListeners();
    _queueSave();
  }

  void _queueSave() {
    final selected = _selectedDate;
    final focused = _focusedDate;
    final mode = _viewMode.index;
    _stateSaveQueue = _stateSaveQueue.then((_) async {
      try {
        await _settingsService.saveCalendarState(
          selectedDate: selected,
          focusedDate: focused,
          viewMode: mode,
        );
      } catch (error) {
        debugPrint('Calendar state could not be saved: $error');
      }
    });
  }

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _clampDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized.isBefore(firstSupportedDate)) return firstSupportedDate;
    if (normalized.isAfter(lastSupportedDate)) return lastSupportedDate;
    return normalized;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void dispose() {
    // Queued writes only touch the storage service and can finish safely.
    super.dispose();
  }
}
