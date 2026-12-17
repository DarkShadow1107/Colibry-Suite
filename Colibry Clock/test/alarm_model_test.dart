import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:zenith_clock/models/alarm_model.dart';
import 'package:zenith_clock/services/alarm_scheduler.dart';

void main() {
  test('converts 12-hour alarm values to 24-hour values', () {
    final midnight = AlarmModel(
      id: 'midnight',
      hour: 12,
      minute: 0,
      isEnabled: true,
      repeatDays: const [],
      label: '',
      snoozeDuration: 5,
      isPm: false,
    );
    final noon = midnight.copyWith(id: 'noon', isPm: true);

    expect(midnight.hour24, 0);
    expect(noon.hour24, 12);
  });

  test('migrates legacy repeat days and ignores invalid entries', () {
    final alarm = AlarmModel.tryFromJson({
      'id': 'legacy',
      'hour': 7,
      'minute': 30,
      'repeatDays': [0, 6, 99],
      'isPm': false,
    }, legacyRepeatDays: true);

    expect(alarm, isNotNull);
    expect(alarm!.repeatDays, [1, 7]);
  });

  test('persists the allocated notification block', () {
    final alarm = AlarmModel(
      id: 'persistent',
      notificationId: 10000,
      hour: 7,
      minute: 30,
      isEnabled: true,
      repeatDays: const [1, 3],
      label: '',
      snoozeDuration: 5,
      isPm: false,
    );

    final restored = AlarmModel.fromJson(alarm.toJson());

    expect(restored.notificationId, 10000);
    expect(
      AlarmScheduler.notificationIdFor('persistent', 1),
      isNot(AlarmScheduler.notificationIdFor('persistent', 2)),
    );
  });

  test('notification blocks can be allocated without overlap', () {
    final first = AlarmScheduler.notificationBaseIdFor('first');
    final second = AlarmScheduler.notificationBaseIdFor(
      'second',
      used: {first},
    );

    expect(
      AlarmScheduler.notificationBlocksOverlap(first, second),
      isFalse,
    );
  });

  test('next alarm follows the configured weekday and local wall time', () {
    zones.initializeTimeZones();
    final location = tz.getLocation('America/New_York');
    final alarm = AlarmModel.fromJson({
      'id': 'weekend',
      'hour': 7,
      'minute': 30,
      'isPm': false,
      'isEnabled': true,
      'repeatDays': [DateTime.sunday],
    });
    final now = tz.TZDateTime(location, 2026, 3, 7, 12);
    final sunday = tz.TZDateTime(location, 2026, 3, 8, 7, 30);
    expect(AlarmScheduler.nextScheduledFire(alarm, now: now), sunday);
    expect(
      AlarmScheduler.nextScheduledFire(
        alarm.copyWith(repeatDays: const []),
        now: now,
      ),
      sunday,
    );
  });
}
