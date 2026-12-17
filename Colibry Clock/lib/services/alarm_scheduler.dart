import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import '../models/alarm_model.dart';

class _ScheduledAlarm {
  final String key;
  final tz.TZDateTime fireAt;
  final DateTimeComponents? repeatComponents;

  const _ScheduledAlarm({
    required this.key,
    required this.fireAt,
    this.repeatComponents,
  });
}

class AlarmScheduler {
  static final AlarmScheduler instance = AlarmScheduler._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _exactAlarmsAllowed = true;
  Future<void>? _initialization;
  Future<void> _operationQueue = Future<void>.value();
  final Map<String, int> _notificationBases = {};

  static const int notificationBlockSize = 9;
  static const int maxNotificationBaseId = 0x7fffffff - notificationBlockSize;

  /// Set by the app shell. Invoked when an alarm notification is tapped (or
  /// when the app is launched from an alarm notification) so the UI can show a
  /// dismiss/snooze sheet.
  static void Function(String alarmId)? onAlarmFired;

  AlarmScheduler._();

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      tz_data.initializeTimeZones();
      await _configureTimezone();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(android: android, iOS: ios);
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        try {
          await androidPlugin.requestNotificationsPermission();
        } catch (error) {
          _logError(
              'request notification permission', error, StackTrace.current);
        }
        try {
          await androidPlugin.requestExactAlarmsPermission();
          _exactAlarmsAllowed =
              await androidPlugin.canScheduleExactNotifications() ?? false;
        } catch (error) {
          // Inexact scheduling is still preferable to silently dropping an
          // alarm when the user has not granted exact-alarm access.
          _exactAlarmsAllowed = false;
          _logError(
              'request exact-alarm permission', error, StackTrace.current);
        }
        try {
          await androidPlugin.requestFullScreenIntentPermission();
        } catch (error) {
          _logError('request full-screen notification permission', error,
              StackTrace.current);
        }
      }
      // If the app was launched by tapping an alarm notification, fire the sheet.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if (launch?.didNotificationLaunchApp == true &&
          payload != null &&
          payload.isNotEmpty) {
        _notifyAlarmFired(payload);
      }
      _initialized = true;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _configureTimezone() async {
    try {
      final name = await const MethodChannel('zenith.clock/system')
          .invokeMethod<String>('getLocalTimezone');
      if (name != null && name.isNotEmpty) {
        tz.setLocalLocation(tz.getLocation(name));
        return;
      }
    } catch (error) {
      debugPrint('Clock could not resolve the device timezone: $error');
    }

    // The Android channel supplies an IANA zone, including DST rules. This
    // fallback keeps non-Android builds on the current local offset.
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

  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      _notifyAlarmFired(payload);
    }
  }

  void _notifyAlarmFired(String alarmId) {
    try {
      onAlarmFired?.call(alarmId);
    } catch (error, stackTrace) {
      _logError('show alarm', error, stackTrace);
    }
  }

  /// Schedule a one-off snooze notification for [minutes] from now.
  Future<void> snooze(String alarmId, int minutes) {
    if (alarmId.isEmpty || minutes <= 0) return Future<void>.value();
    return _enqueue(() => _snooze(alarmId, minutes));
  }

  Future<void> _snooze(String alarmId, int minutes) async {
    try {
      await initialize();
      if (!_initialized) return;
      final fire = tz.TZDateTime.now(tz.local).add(
        Duration(minutes: minutes.clamp(1, 120).toInt()),
      );
      await _plugin.zonedSchedule(
        _notificationIdFor(_baseFor(alarmId), notificationBlockSize - 1),
        'Clock alarm',
        'Snoozed alarm',
        fire,
        _notificationDetails,
        androidScheduleMode: _scheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: alarmId,
      );
    } catch (error, stackTrace) {
      _logError('schedule snooze', error, stackTrace);
    }
  }

  static int notificationBaseIdFor(
    String alarmId, {
    Set<int> used = const <int>{},
  }) {
    var hash = 0x811c9dc5;
    for (final codeUnit in alarmId.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    var candidate =
        (hash % maxNotificationBaseId).clamp(1, maxNotificationBaseId).toInt();
    while (used.any((other) => notificationBlocksOverlap(candidate, other))) {
      candidate += notificationBlockSize;
      if (candidate > maxNotificationBaseId) candidate = 1;
    }
    return candidate;
  }

  static bool notificationBlocksOverlap(int first, int second) {
    if (first <= 0 || second <= 0) return true;
    return first < second + notificationBlockSize &&
        second < first + notificationBlockSize;
  }

  static int notificationIdFor(String alarmId, int slot) {
    final normalizedSlot = slot.clamp(0, notificationBlockSize - 1).toInt();
    return notificationBaseIdFor(alarmId) + normalizedSlot;
  }

  int _baseFor(String alarmId) =>
      _notificationBases[alarmId] ?? notificationBaseIdFor(alarmId);

  int _notificationIdFor(int base, int slot) {
    return (base + slot).clamp(1, 0x7fffffff).toInt();
  }

  static tz.TZDateTime? nextScheduledFire(
    AlarmModel alarm, {
    tz.TZDateTime? now,
  }) {
    if (!alarm.isEnabled) return null;
    tz.TZDateTime? next;
    for (final occurrence
        in _nextFires(alarm, now ?? tz.TZDateTime.now(tz.local))) {
      if (next == null || occurrence.fireAt.isBefore(next)) {
        next = occurrence.fireAt;
      }
    }
    return next;
  }

  static List<_ScheduledAlarm> _nextFires(AlarmModel alarm, tz.TZDateTime now) {
    tz.TZDateTime atDayOffset(int offset) => tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day + offset,
          alarm.hour24,
          alarm.minute,
        );

    if (alarm.repeatDays.isEmpty) {
      final base = atDayOffset(0);
      final fire = base.isAfter(now) ? base : atDayOffset(1);
      return [_ScheduledAlarm(key: alarm.id, fireAt: fire)];
    }

    final result = <_ScheduledAlarm>[];
    for (final weekday
        in alarm.repeatDays.where((day) => day >= 1 && day <= 7)) {
      final offset = (weekday - now.weekday + 7) % 7;
      var candidate = atDayOffset(offset);
      if (!candidate.isAfter(now)) {
        candidate = atDayOffset(offset + 7);
      }
      result.add(
        _ScheduledAlarm(
          key: '${alarm.id}:$weekday',
          fireAt: candidate,
          repeatComponents: DateTimeComponents.dayOfWeekAndTime,
        ),
      );
    }
    return result;
  }

  Future<void> schedule(AlarmModel alarm) {
    if (alarm.id.isEmpty) return Future<void>.value();
    return _enqueue(() => _schedule(alarm));
  }

  Future<void> _schedule(AlarmModel alarm) async {
    try {
      await initialize();
      if (!_initialized) return;
      final base = alarm.notificationId ?? notificationBaseIdFor(alarm.id);
      _notificationBases[alarm.id] = base;
      await _cancelScheduled(alarm.id, notificationBaseId: base);
      if (!alarm.isEnabled) return;
      for (final scheduled in _nextFires(alarm, tz.TZDateTime.now(tz.local))) {
        final slot = scheduled.repeatComponents == null
            ? 0
            : int.parse(scheduled.key.split(':').last);
        await _plugin.zonedSchedule(
          _notificationIdFor(base, slot),
          'Clock alarm',
          alarm.label.isEmpty ? 'Alarm' : alarm.label,
          scheduled.fireAt,
          _notificationDetails,
          androidScheduleMode: _scheduleMode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: scheduled.repeatComponents,
          payload: alarm.id,
        );
      }
    } catch (error, stackTrace) {
      _logError('schedule alarm', error, stackTrace);
    }
  }

  Future<void> cancel(String alarmId, {int? notificationId}) {
    if (alarmId.isEmpty) return Future<void>.value();
    return _enqueue(
      () => _cancel(alarmId, notificationId: notificationId),
    );
  }

  Future<void> _cancel(String alarmId, {int? notificationId}) async {
    try {
      await initialize();
      if (_initialized) {
        await _cancelScheduled(
          alarmId,
          notificationBaseId: notificationId ?? _baseFor(alarmId),
        );
        _notificationBases.remove(alarmId);
      }
    } catch (error, stackTrace) {
      _logError('cancel alarm', error, stackTrace);
    }
  }

  Future<void> rescheduleAll(List<AlarmModel> alarms) {
    return _enqueue(() => _rescheduleAll(alarms));
  }

  Future<void> _rescheduleAll(List<AlarmModel> alarms) async {
    try {
      await initialize();
      if (!_initialized) return;
      // This clears notifications for alarms deleted while the app was not
      // running, then schedules the current persisted snapshot.
      await _plugin.cancelAll();
      _notificationBases.clear();
      for (final alarm in alarms) {
        await _schedule(alarm);
      }
    } catch (error, stackTrace) {
      _logError('reschedule alarms', error, stackTrace);
    }
  }

  Future<void> _cancelScheduled(
    String alarmId, {
    required int notificationBaseId,
  }) async {
    await Future.wait([
      _plugin.cancel(_notificationIdFor(notificationBaseId, 0)),
      ...List.generate(
        7,
        (index) => _plugin.cancel(
          _notificationIdFor(notificationBaseId, index + 1),
        ),
      ),
      _plugin.cancel(
        _notificationIdFor(notificationBaseId, notificationBlockSize - 1),
      ),
    ]);
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _operationQueue.then<void>((_) => operation());
    _operationQueue = next.catchError((_) {});
    return next;
  }

  AndroidScheduleMode get _scheduleMode => _exactAlarmsAllowed
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  NotificationDetails get _notificationDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          'zenith_alarms',
          'Alarms',
          channelDescription: 'Clock alarms',
          importance: Importance.max,
          priority: Priority.high,
          fullScreenIntent: true,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  void _logError(String operation, Object error, StackTrace stackTrace) {
    debugPrint('Clock could not $operation: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
