import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/note.dart';

class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static Future<void>? _initialization;
  static Future<void> _operationTail = Future<void>.value();
  static bool _permissionRequested = false;
  static const _scheduledOccurrences = 24;
  static const _maxAdvanceOccurrences = 10000;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'zenith_notes_reminders',
      'Note reminders',
      channelDescription: 'Reminders set on notes',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  static Future<void> init() {
    if (_initialized) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  static Future<void> _initialize() async {
    try {
      tzdata.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: android,
        iOS: ios,
        macOS: ios,
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      _initialization = null;
      debugPrint('ReminderService init error: $e');
    }
  }

  static int _noteIdToNotificationId(String noteId) {
    var h = 0;
    for (final c in noteId.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }

  static Future<void> schedule(Note note) async {
    return _enqueue(() => _schedule(note));
  }

  static Future<void> _schedule(Note note) async {
    await init();
    if (!_initialized || note.reminderAt == null) return;
    await _requestPermissionIfNeeded();
    try {
      await _cancel(note.id);
      final now = tz.TZDateTime.now(tz.local);
      final base = tz.TZDateTime.from(note.reminderAt!, tz.local);
      var firstIndex = _firstFutureIndex(base, note.recurring, now);
      final slots = note.recurring == RecurringInterval.none
          ? 1
          : _scheduledOccurrences;
      for (int slot = 0; slot < slots; slot++) {
        final occurrence = _occurrence(base, note.recurring, firstIndex + slot);
        if (!occurrence.isAfter(tz.TZDateTime.now(tz.local))) continue;
        try {
          await _plugin.zonedSchedule(
            _occurrenceId(note.id, slot),
            note.title.isEmpty ? 'Note Reminder' : note.title,
            note.content.isEmpty
                ? 'You have a reminder for this note.'
                : note.content.substring(
                    0,
                    note.content.length > 100 ? 100 : note.content.length,
                  ),
            occurrence,
            _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: note.id,
          );
        } catch (e) {
          debugPrint('ReminderService occurrence error: $e');
        }
      }
    } catch (e) {
      debugPrint('ReminderService schedule error: $e');
    }
  }

  static Future<void> cancel(String noteId) async {
    return _enqueue(() => _cancel(noteId));
  }

  static Future<void> _cancel(String noteId) async {
    await init();
    if (!_initialized) return;
    try {
      for (int i = 0; i < _scheduledOccurrences; i++) {
        await _plugin.cancel(_occurrenceId(noteId, i));
      }
    } catch (e) {
      debugPrint('ReminderService cancel error: $e');
    }
  }

  static Future<void> _requestPermissionIfNeeded() async {
    if (_permissionRequested || !Platform.isAndroid) return;
    _permissionRequested = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('ReminderService permission request failed: $error');
    }
  }

  static Future<void> _enqueue(Future<void> Function() operation) {
    final result = _operationTail.then((_) => operation());
    _operationTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('ReminderService operation failed: $error\n$stack');
      },
    );
    return result;
  }

  /// Unique notification id per scheduled occurrence.
  static int _occurrenceId(String noteId, int index) {
    final base = _noteIdToNotificationId(noteId);
    final combined = (base + index * 2654435761) & 0x7fffffff;
    return combined == 0 ? 1 : combined;
  }

  static int _firstFutureIndex(
    tz.TZDateTime base,
    RecurringInterval recurring,
    tz.TZDateTime now,
  ) {
    if (recurring == RecurringInterval.none) return 0;
    var index = 0;
    while (index < _maxAdvanceOccurrences &&
        !_occurrence(base, recurring, index).isAfter(now)) {
      index++;
    }
    return index;
  }

  /// The [index]-th future occurrence of a recurring reminder whose first
  /// occurrence is [base].
  static tz.TZDateTime _occurrence(
    tz.TZDateTime base,
    RecurringInterval recurring,
    int index,
  ) {
    switch (recurring) {
      case RecurringInterval.none:
        return base;
      case RecurringInterval.daily:
        return base.add(Duration(days: index));
      case RecurringInterval.weekly:
        return base.add(Duration(days: 7 * index));
      case RecurringInterval.monthly:
        return _addMonths(base, index);
      case RecurringInterval.yearly:
        return _addMonths(base, 12 * index);
    }
  }

  /// Adds [months] to a [tz.TZDateTime], clamping the day for short months.
  static tz.TZDateTime _addMonths(tz.TZDateTime dt, int months) {
    var year = dt.year + ((dt.month - 1 + months) ~/ 12);
    var month = ((dt.month - 1 + months) % 12) + 1;
    var day = dt.day;
    final lastDay = DateTime(year, month + 1, 0).day;
    if (day > lastDay) day = lastDay;
    return tz.TZDateTime(
      dt.location,
      year,
      month,
      day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    );
  }
}
