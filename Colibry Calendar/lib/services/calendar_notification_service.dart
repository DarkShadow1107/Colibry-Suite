import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/calendar_event.dart';

/// Owns all calendar reminders in one place.
///
/// Reminder ids are derived from the event id, so editing an event cancels
/// stale reminders before scheduling the new snapshot. Recurring events get a
/// small rolling window of future reminders and are refreshed when the app
/// starts.
class CalendarNotificationService {
  CalendarNotificationService._();

  static final CalendarNotificationService instance =
      CalendarNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;
  bool _initialized = false;
  bool _permissionRequested = false;
  Future<void>? _permissionRequest;
  Future<void> _operationQueue = Future<void>.value();

  static const _channelId = 'zenith_calendar_reminders';
  static const _channelName = 'Calendar reminders';
  static const _scheduledSlots = 32;

  Future<void> initialize({bool requestPermission = true}) async {
    if (!_initialized) {
      await (_initialization ??=
          _initialize(requestPermission: requestPermission));
    }
    if (requestPermission) await _requestPermission();
  }

  Future<void> _initialize({required bool requestPermission}) async {
    try {
      tz_data.initializeTimeZones();
      try {
        final dynamic timezoneInfo = await FlutterTimezone.getLocalTimezone();
        final timezoneName =
            timezoneInfo is String ? timezoneInfo : timezoneInfo.name as String;
        tz.setLocalLocation(tz.getLocation(timezoneName));
      } catch (error) {
        debugPrint('Device timezone could not be resolved: $error');
        final offset = DateTime.now().timeZoneOffset.inSeconds * 1000;
        tz.setLocalLocation(
          tz.Location(
            'Local',
            const [],
            const [],
            [tz.TimeZone(offset, isDst: false, abbreviation: 'LOCAL')],
          ),
        );
      }
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      final apple = DarwinInitializationSettings(
        requestAlertPermission: requestPermission,
        requestBadgePermission: requestPermission,
        requestSoundPermission: requestPermission,
      );
      final settings = InitializationSettings(
        android: android,
        iOS: apple,
        macOS: apple,
      );
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );
      _initialized = true;
    } catch (error) {
      _initialization = null;
      debugPrint('Calendar notifications could not initialize: $error');
    }
  }

  Future<void> _requestPermission() {
    if (_permissionRequested || !Platform.isAndroid) {
      return Future<void>.value();
    }
    return _permissionRequest ??= () async {
      try {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } finally {
        _permissionRequested = true;
        _permissionRequest = null;
      }
    }();
  }

  void _onNotificationTapped(NotificationResponse response) {
    // The payload is the event id. The app opens to the persisted calendar
    // state naturally; keeping this callback local avoids coupling the
    // notification plugin to widget lifecycle.
    debugPrint('Calendar reminder opened: ${response.payload ?? ''}');
  }

  Future<void> schedule(CalendarEvent event) {
    return _enqueue(() => _schedule(event));
  }

  Future<void> _schedule(CalendarEvent event) async {
    if (event.reminderMinutes <= 0 || event.isCompleted) {
      if (_initialized) await _cancel(event.id);
      return;
    }
    await initialize();
    if (!_initialized) return;

    try {
      await _cancel(event.id);

      final now = tz.TZDateTime.now(tz.local);
      final dates = _occurrenceDates(event, now);
      for (var index = 0; index < dates.length; index++) {
        final date = dates[index];
        final hour = event.isAllDay ? 9 : event.startDate.hour;
        final minute = event.isAllDay ? 0 : event.startDate.minute;
        final start = tz.TZDateTime(
          tz.local,
          date.year,
          date.month,
          date.day,
          hour,
          minute,
        );
        final fireAt = start.subtract(Duration(minutes: event.reminderMinutes));
        if (!fireAt.isAfter(now)) continue;

        await _plugin.zonedSchedule(
          notificationIdFor(event.id, index),
          event.title,
          event.isAllDay
              ? (event.isTask ? 'Due today' : 'Today at 09:00')
              : (event.isTask
                  ? 'Due at ${_formatTime(start)}'
                  : 'Starts at ${_formatTime(start)}'),
          fireAt,
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: event.id,
        );
      }
    } catch (error) {
      debugPrint('Calendar reminder could not be scheduled: $error');
    }
  }

  Future<void> cancel(String eventId) {
    return _enqueue(() => _cancel(eventId));
  }

  Future<void> _cancel(String eventId) async {
    await initialize();
    if (!_initialized || eventId.isEmpty) return;
    try {
      for (var index = 0; index < _scheduledSlots; index++) {
        await _plugin.cancel(notificationIdFor(eventId, index));
      }
    } catch (error) {
      debugPrint('Calendar reminder could not be cancelled: $error');
    }
  }

  Future<void> rescheduleAll(List<CalendarEvent> events) {
    return _enqueue(() => _rescheduleAll(events));
  }

  Future<void> _rescheduleAll(List<CalendarEvent> events) async {
    if (events.isEmpty ||
        !events.any(
          (event) => event.reminderMinutes > 0 && !event.isCompleted,
        )) {
      await initialize(requestPermission: false);
      if (_initialized) await _plugin.cancelAll();
      return;
    }
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
      for (final event in events) {
        await _schedule(event);
      }
    } catch (error) {
      debugPrint('Calendar reminders could not be restored: $error');
    }
  }

  List<DateTime> _occurrenceDates(CalendarEvent event, tz.TZDateTime now) {
    final startDay = DateTime(
      event.startDate.year,
      event.startDate.month,
      event.startDate.day,
    );
    if (!event.hasRecurrence) return [startDay];

    final dates = <DateTime>[];
    final horizon = DateTime(now.year, now.month, now.day + 370);
    final today = DateTime(now.year, now.month, now.day);
    for (var day = startDay.isBefore(today) ? today : startDay;
        !day.isAfter(horizon) && dates.length < _scheduledSlots;
        day = DateTime(day.year, day.month, day.day + 1)) {
      // Notifications belong to occurrence starts, not every day covered by
      // a multi-day occurrence.
      if (event.recurrenceRule!.occursOnDate(day, event.startDate)) {
        final start = tz.TZDateTime(tz.local, day.year, day.month, day.day,
            event.isAllDay ? 9 : event.startDate.hour,
            event.isAllDay ? 0 : event.startDate.minute);
        if (start.subtract(Duration(minutes: event.reminderMinutes)).isAfter(now)) {
          dates.add(day);
        }
      }
    }
    return dates;
  }

  static int notificationIdFor(String eventId, int slot) {
    var hash = 0x811c9dc5;
    for (final codeUnit in '$eventId:$slot'.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _operationQueue.then<void>((_) => operation());
    _operationQueue = next.catchError((_) {});
    return next;
  }

  String _formatTime(tz.TZDateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Reminders for calendar events',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
    macOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );
}
