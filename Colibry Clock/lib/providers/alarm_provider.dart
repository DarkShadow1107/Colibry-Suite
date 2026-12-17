import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/alarm_model.dart';
import '../services/settings_service.dart';
import '../services/alarm_scheduler.dart';

class AlarmProvider extends ChangeNotifier {
  final List<AlarmModel> _alarms = [];
  Future<void> _syncQueue = Future<void>.value();
  Future<void>? _initFuture;
  bool _hasLocalChanges = false;
  bool _isDisposed = false;

  List<AlarmModel> get alarms => List.unmodifiable(_alarms);

  List<AlarmModel> get sortedAlarms {
    final sorted = List<AlarmModel>.from(_alarms);
    sorted.sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes));
    return sorted;
  }

  ({AlarmModel alarm, DateTime fireAt})? _nextAlarm(tz.TZDateTime now) {
    ({AlarmModel alarm, DateTime fireAt})? next;
    for (final alarm in _alarms) {
      final fireAt = AlarmScheduler.nextScheduledFire(alarm, now: now);
      if (fireAt != null && (next == null || fireAt.isBefore(next.fireAt))) {
        next = (alarm: alarm, fireAt: fireAt);
      }
    }
    return next;
  }

  AlarmModel? get nextAlarm => _nextAlarm(tz.TZDateTime.now(tz.local))?.alarm;

  String get nextAlarmText {
    final now = tz.TZDateTime.now(tz.local);
    final next = _nextAlarm(now);
    if (next == null) return 'No alarms set';
    final diff = (next.fireAt.difference(now).inSeconds / 60).ceil();
    final days = diff ~/ (24 * 60);
    if (days > 0) return 'Alarm in ${days}d ${diff ~/ 60 % 24}h';
    final hours = diff ~/ 60;
    final minutes = diff % 60;
    if (hours > 0) return 'Alarm in ${hours}h ${minutes}m';
    return 'Alarm in ${minutes}m';
  }

  void addAlarm(AlarmModel alarm) {
    if (alarm.id.isEmpty) return;
    final existingIndex = _alarms.indexWhere((a) => a.id == alarm.id);
    final normalizedAlarm = existingIndex >= 0
        ? alarm.copyWith(
            notificationId:
                alarm.notificationId ?? _alarms[existingIndex].notificationId,
          )
        : _assignNotificationId(alarm, _alarms);
    if (existingIndex >= 0) {
      _alarms[existingIndex] = normalizedAlarm;
    } else {
      _alarms.add(normalizedAlarm);
    }
    _hasLocalChanges = true;
    _notifyListeners();
    unawaited(_persistAndSchedule());
  }

  void updateAlarm(String id, AlarmModel updated) {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index == -1 || updated.id.isEmpty) return;
    final previous = _alarms[index];
    final normalized = updated.copyWith(
      notificationId: updated.notificationId ?? previous.notificationId,
    );
    _alarms[index] = normalized;
    _hasLocalChanges = true;
    _notifyListeners();
    unawaited(_persistAndSchedule(
      cancelledId: normalized.id == id ? null : id,
      cancelledNotificationId:
          normalized.id == id ? null : previous.notificationId,
    ));
  }

  void removeAlarm(String id) {
    final removed = _alarms.where((alarm) => alarm.id == id).toList();
    if (removed.isEmpty) return;
    _alarms.removeWhere((alarm) => alarm.id == id);
    _hasLocalChanges = true;
    _notifyListeners();
    // Cancelling the removed notification is essential; scheduling the
    // remaining alarms alone cannot remove an alarm that is no longer in the
    // persisted list.
    unawaited(
      _persistAndSchedule(
        cancelledId: id,
        cancelledNotificationId: removed.first.notificationId,
      ),
    );
  }

  void toggleAlarm(String id) {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index == -1) return;
    _alarms[index] = _alarms[index].copyWith(
      isEnabled: !_alarms[index].isEnabled,
    );
    _hasLocalChanges = true;
    _notifyListeners();
    unawaited(_persistAndSchedule());
  }

  void setAlarmEnabled(String id, bool enabled) {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index == -1 || _alarms[index].isEnabled == enabled) return;
    _alarms[index] = _alarms[index].copyWith(isEnabled: enabled);
    _hasLocalChanges = true;
    _notifyListeners();
    unawaited(_persistAndSchedule());
  }

  AlarmModel? getAlarmById(String id) {
    for (final alarm in _alarms) {
      if (alarm.id == id) return alarm;
    }
    return null;
  }

  void loadAlarms(List<AlarmModel> saved) {
    if (_hasLocalChanges) return;
    _alarms
      ..clear()
      ..addAll(_uniqueAlarms(saved));
    _notifyListeners();
  }

  Future<void> init() {
    return _initFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final saved = await SettingsService.loadAlarmsSafely();
      if (saved != null && !_hasLocalChanges) {
        _alarms
          ..clear()
          ..addAll(_uniqueAlarms(saved));
      }

      // A full reschedule clears notifications for alarms removed while the
      // app was not running. Persist only when the read completed safely.
      await _persistAndSchedule(
        rescheduleAll: true,
        persist: saved != null,
      );
    } catch (error, stackTrace) {
      _logError('initialize alarms', error, stackTrace);
    } finally {
      _notifyListeners();
    }
  }

  Future<void> _persistAndSchedule({
    String? cancelledId,
    int? cancelledNotificationId,
    bool rescheduleAll = false,
    bool persist = true,
  }) {
    final snapshot = List<AlarmModel>.from(_alarms);
    final next = _syncQueue.then((_) async {
      try {
        if (persist) await SettingsService.saveAlarms(snapshot);

        if (rescheduleAll) {
          await AlarmScheduler.instance.rescheduleAll(snapshot);
          return;
        }

        if (cancelledId != null) {
          await AlarmScheduler.instance.cancel(
            cancelledId,
            notificationId: cancelledNotificationId,
          );
        }
        for (final alarm in snapshot) {
          await AlarmScheduler.instance.schedule(alarm);
        }
      } catch (error, stackTrace) {
        _logError('persist alarms', error, stackTrace);
      }
    });
    _syncQueue = next;
    return next;
  }

  List<AlarmModel> _uniqueAlarms(Iterable<AlarmModel> alarms) {
    final result = <AlarmModel>[];
    final ids = <String>{};
    for (final alarm in alarms) {
      if (alarm.id.isEmpty || !ids.add(alarm.id)) continue;
      result.add(_assignNotificationId(alarm, result));
    }
    return result;
  }

  AlarmModel _assignNotificationId(
    AlarmModel alarm,
    Iterable<AlarmModel> existing,
  ) {
    final used =
        existing.map((item) => item.notificationId).whereType<int>().toSet();
    final current = alarm.notificationId;
    if (current != null &&
        current > 0 &&
        current <= AlarmScheduler.maxNotificationBaseId &&
        !used.any((other) =>
            AlarmScheduler.notificationBlocksOverlap(current, other))) {
      return alarm;
    }
    return alarm.copyWith(
      notificationId:
          AlarmScheduler.notificationBaseIdFor(alarm.id, used: used),
    );
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  void _logError(String operation, Object error, StackTrace stackTrace) {
    debugPrint('Clock could not $operation: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
