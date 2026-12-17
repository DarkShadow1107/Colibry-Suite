import 'dart:async';

import 'package:flutter/material.dart';
import '../models/calendar_event.dart';
import '../models/task_priority.dart';
import '../services/calendar_storage_service.dart';
import '../services/calendar_notification_service.dart';
import '../services/calendar_widget_service.dart';

class EventProvider extends ChangeNotifier {
  EventProvider({CalendarStorageService? storageService})
      : _storageService = storageService ?? CalendarStorageService();

  final CalendarStorageService _storageService;
  final CalendarNotificationService _notificationService =
      CalendarNotificationService.instance;
  final CalendarWidgetService _widgetService = CalendarWidgetService.instance;
  List<CalendarEvent> _events = [];
  Future<void> _saveQueue = Future<void>.value();
  Future<void> _notificationQueue = Future<void>.value();
  Future<void> _widgetQueue = Future<void>.value();
  String? _lastStorageError;
  Future<void>? _loadFuture;
  bool _hasLocalChanges = false;
  bool _isDisposed = false;
  bool _storageReadFailed = false;
  bool _retryingStorage = false;

  // In-memory cache for date lookups.  Recurrence evaluation can be
  // expensive, and the month grid asks for the same dates repeatedly.
  final Map<String, List<CalendarEvent>> _dateCache = {};
  bool _dateCacheValid = false;

  List<CalendarEvent> get events => List.unmodifiable(_events);
  List<CalendarEvent> get tasks => List.unmodifiable(
        _events.where((event) => event.isTask),
      );
  List<CalendarEvent> get calendarEvents => List.unmodifiable(
        _events.where((event) => !event.isTask),
      );
  bool get isEmpty => _events.isEmpty;
  int get eventCount => _events.length;
  String? get lastStorageError => _lastStorageError;
  bool get storageReadFailed => _storageReadFailed;
  bool get retryingStorage => _retryingStorage;

  Future<void> loadEvents() => _loadFuture ??= _loadEvents();

  Future<void> retryStorage() async {
    if (_isDisposed || _retryingStorage || _lastStorageError == null) return;
    _retryingStorage = true;
    notifyListeners();
    try {
      if (_storageReadFailed) {
        _loadFuture = _loadEvents();
        await _loadFuture;
      } else {
        await _save();
      }
    } finally {
      _retryingStorage = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> _loadEvents() async {
    late final List<CalendarEvent> loaded;
    try {
      loaded = await _storageService.loadEvents();
    } catch (error) {
      if (!_isDisposed) {
        _storageReadFailed = true;
        _lastStorageError = error.toString();
        notifyListeners();
      }
      return;
    }
    if (_isDisposed) return;
    _storageReadFailed = false;
    _lastStorageError = null;
    // A user edit made while storage was being read is newer than the load
    // snapshot and must not be replaced by a late result.
    if (!_hasLocalChanges) _events = loaded;
    _invalidateDateCache();
    notifyListeners();
    // Restoring reminders must not delay the first frame.
    unawaited(
      _queueNotification(
        () => _notificationService.rescheduleAll(List.unmodifiable(_events)),
      ),
    );
    unawaited(_queueWidget());
  }

  void _invalidateDateCache() {
    _dateCache.clear();
    _dateCacheValid = false;
  }

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _save() {
    final snapshot = List<CalendarEvent>.unmodifiable(_events);
    _saveQueue = _saveQueue.then((_) async {
      try {
        await _storageService.saveEvents(snapshot);
        _lastStorageError = null;
      } catch (error) {
        _lastStorageError = error.toString();
        debugPrint('Calendar events could not be saved: $error');
      }
      notifyListeners();
    });
    return _saveQueue;
  }

  Future<void> _queueNotification(Future<void> Function() operation) {
    _notificationQueue = _notificationQueue.then((_) async {
      try {
        await operation();
      } catch (error) {
        debugPrint('Calendar notification operation failed: $error');
      }
    });
    return _notificationQueue;
  }

  Future<void> _queueWidget() {
    final snapshot = List<CalendarEvent>.unmodifiable(_events);
    _widgetQueue = _widgetQueue.then((_) async {
      try {
        await _widgetService.refresh(snapshot);
      } catch (error) {
        debugPrint('Calendar home widget operation failed: $error');
      }
    });
    return _widgetQueue;
  }

  List<CalendarEvent> getEventsForDate(DateTime date) {
    final key = _dateKey(date);
    if (_dateCacheValid && _dateCache.containsKey(key)) {
      return List.unmodifiable(_dateCache[key]!);
    }

    final result = _events.where((e) => e.occursOnDate(date)).toList()
      ..sort((a, b) {
        if (a.isAllDay && !b.isAllDay) return -1;
        if (!a.isAllDay && b.isAllDay) return 1;
        return a.startDate.compareTo(b.startDate);
      });

    _dateCache[key] = result;
    while (_dateCache.length > 186) {
      _dateCache.remove(_dateCache.keys.first);
    }
    _dateCacheValid = true;
    return List.unmodifiable(result);
  }

  List<CalendarEvent> getEventsForRange(DateTime start, DateTime end) {
    final rangeStart = DateTime(start.year, start.month, start.day);
    final rangeEnd = DateTime(end.year, end.month, end.day);
    final seen = <String>{};
    final result = <CalendarEvent>[];

    var current = rangeStart;
    while (!current.isAfter(rangeEnd)) {
      for (final event in getEventsForDate(current)) {
        if (seen.add(event.id)) {
          result.add(event);
        }
      }
      current = DateTime(current.year, current.month, current.day + 1);
    }

    result.sort((a, b) => a.startDate.compareTo(b.startDate));
    return result;
  }

  bool hasEvents(DateTime date) {
    return getEventsForDate(date).isNotEmpty;
  }

  Future<void> addEvent(CalendarEvent event) async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    final existingIndex = _events.indexWhere((e) => e.id == event.id);
    if (existingIndex == -1) {
      _events = [..._events, event];
    } else {
      _events = [
        for (var index = 0; index < _events.length; index++)
          index == existingIndex ? event : _events[index],
      ];
    }
    _hasLocalChanges = true;
    _invalidateDateCache();
    notifyListeners();
    await Future.wait([
      _save(),
      _queueNotification(() => _notificationService.schedule(event)),
      _queueWidget(),
    ]);
  }

  Future<void> updateEvent(CalendarEvent updatedEvent) async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    final index = _events.indexWhere((e) => e.id == updatedEvent.id);
    if (index == -1) return;
    final event = updatedEvent.copyWith();
    _events = [
      for (var itemIndex = 0; itemIndex < _events.length; itemIndex++)
        itemIndex == index ? event : _events[itemIndex],
    ];
    _hasLocalChanges = true;
    _invalidateDateCache();
    notifyListeners();
    await Future.wait([
      _save(),
      _queueNotification(() => _notificationService.schedule(event)),
      _queueWidget(),
    ]);
  }

  Future<void> toggleTask(String taskId) async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    final task = getEventById(taskId);
    if (task == null || !task.isTask) return;
    await updateEvent(task.copyWith(isCompleted: !task.isCompleted));
  }

  Future<void> duplicateEvent(String eventId) async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    final source = getEventById(eventId);
    if (source == null) return;
    const offset = Duration(days: 1);
    final copy = source.copyWith(
      id: '${source.id}-copy-${DateTime.now().microsecondsSinceEpoch}',
      startDate: source.startDate.add(offset),
      endDate: source.endDate.add(offset),
      isCompleted: false,
    );
    await addEvent(copy);
  }

  List<CalendarEvent> getTasks({bool includeCompleted = true}) {
    final result = _events
        .where((event) => event.isTask)
        .where((event) => includeCompleted || !event.isCompleted)
        .toList()
      ..sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        final priority = b.taskPriority.weight.compareTo(a.taskPriority.weight);
        if (priority != 0) return priority;
        return a.startDate.compareTo(b.startDate);
      });
    return result;
  }

  Future<void> deleteEvent(String eventId) async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    final hadEvent = _events.any((event) => event.id == eventId);
    if (!hadEvent) return;
    _events = _events.where((event) => event.id != eventId).toList();
    _hasLocalChanges = true;
    _invalidateDateCache();
    notifyListeners();
    await Future.wait([
      _save(),
      _queueNotification(() => _notificationService.cancel(eventId)),
      _queueWidget(),
    ]);
  }

  Future<void> clearAllEvents() async {
    await loadEvents();
    if (_isDisposed || _storageReadFailed) return;
    _hasLocalChanges = true;
    if (_events.isEmpty) {
      await Future.wait([
        // Write the empty snapshot through the same queue as normal saves.
        // A direct remove can race a previously queued stale snapshot.
        _save(),
        _queueNotification(
          () => _notificationService.rescheduleAll(<CalendarEvent>[]),
        ),
        _queueWidget(),
      ]);
      return;
    }
    _events = [];
    _invalidateDateCache();
    notifyListeners();
    await Future.wait([
      _save(),
      _queueNotification(
        () => _notificationService.rescheduleAll(<CalendarEvent>[]),
      ),
      _queueWidget(),
    ]);
  }

  CalendarEvent? getEventById(String id) {
    try {
      return _events.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  List<CalendarEvent> getUpcomingEvents({int days = 30}) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final seen = <String>{};
    final events = <CalendarEvent>[];

    for (int i = 0; i <= days; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      for (final event in getEventsForDate(date)) {
        if (event.isTask && event.isCompleted) continue;
        if (seen.add(event.id)) {
          events.add(_eventForOccurrence(event, date));
        }
      }
    }

    return events;
  }

  CalendarEvent _eventForOccurrence(CalendarEvent event, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      event.startDate.hour,
      event.startDate.minute,
      event.startDate.second,
      event.startDate.millisecond,
      event.startDate.microsecond,
    );
    final originalStart = DateTime.utc(
      event.startDate.year,
      event.startDate.month,
      event.startDate.day,
    );
    final originalEnd = DateTime.utc(
      event.endDate.year,
      event.endDate.month,
      event.endDate.day,
    );
    final daySpan = originalEnd.difference(originalStart).inDays;
    final end = event.isAllDay
        ? DateTime(day.year, day.month, day.day + daySpan, 23, 59)
        : start.add(event.endDate.difference(event.startDate));
    return event.copyWith(startDate: start, endDate: end);
  }

  List<CalendarEvent> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return _events.where((e) {
      return (q == 'task' && e.isTask) ||
          (q == 'event' && !e.isTask) ||
          (q == 'open' && e.isTask && !e.isCompleted) ||
          (q == 'completed' && e.isTask && e.isCompleted) ||
          e.title.toLowerCase().contains(q) ||
          (e.description?.toLowerCase().contains(q) ?? false) ||
          (e.location?.toLowerCase().contains(q) ?? false) ||
          e.participants.any((p) =>
              p.name.toLowerCase().contains(q) ||
              (p.email?.toLowerCase().contains(q) ?? false));
    }).toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }
}
