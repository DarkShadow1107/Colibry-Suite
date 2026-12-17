import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:zenith_calendar/models/calendar_event.dart';
import 'package:zenith_calendar/models/event_category.dart';
import 'package:zenith_calendar/models/recurrence_rule.dart';
import 'package:zenith_calendar/models/task_priority.dart';
import 'package:zenith_calendar/services/ical_service.dart';
import 'package:zenith_calendar/services/calendar_storage_service.dart';
import 'package:zenith_calendar/services/calendar_notification_service.dart';
import 'package:zenith_calendar/providers/event_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CalendarEvent', () {
    test('event serialization to and from JSON', () {
      final event = CalendarEvent(
        id: 'test-1',
        title: 'Test Event',
        description: 'A test',
        location: 'Office',
        startDate: DateTime(2026, 6, 10, 9, 0),
        endDate: DateTime(2026, 6, 10, 10, 0),
        category: EventCategory.work,
      );

      final json = event.toJson();
      final restored = CalendarEvent.fromJson(json);

      expect(restored.id, event.id);
      expect(restored.title, event.title);
      expect(restored.category, event.category);
    });

    test('task state, priority, and palette color survive JSON', () {
      final task = CalendarEvent(
        id: 'task-1',
        title: 'Prepare presentation',
        startDate: DateTime(2026, 6, 10, 9),
        endDate: DateTime(2026, 6, 10, 9),
        isTask: true,
        isCompleted: true,
        taskPriority: TaskPriority.urgent,
        customColor: const Color(0xFFFF2E93),
      );

      final restored = CalendarEvent.fromJson(task.toJson());

      expect(restored.isTask, true);
      expect(restored.isCompleted, true);
      expect(restored.taskPriority, TaskPriority.urgent);
      expect(restored.displayColor, const Color(0xFFFF2E93));
    });

    test('occursOnDate for non-recurring event', () {
      final event = CalendarEvent(
        id: 'test-2',
        title: 'One-time',
        startDate: DateTime(2026, 6, 15),
        endDate: DateTime(2026, 6, 15, 23, 59),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 15)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 16)), false);
    });

    test('occursOnDate with daily recurrence', () {
      final event = CalendarEvent(
        id: 'test-3',
        title: 'Daily',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
        recurrenceRule:
            const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 1)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 5)), true);
      expect(event.occursOnDate(DateTime(2026, 5, 31)), false);
    });

    test('occursOnDate with weekly recurrence', () {
      final event = CalendarEvent(
        id: 'test-4',
        title: 'Weekly Mon',
        startDate: DateTime(2026, 6, 1), // A Monday
        endDate: DateTime(2026, 6, 1, 23, 59),
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          daysOfWeek: [0], // Monday
        ),
      );

      // June 1, 2026 is a Monday
      expect(event.occursOnDate(DateTime(2026, 6, 1)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 8)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 2)), false); // Tuesday
    });

    test('weekly max occurrences counts matching days, not weeks', () {
      final event = CalendarEvent(
        id: 'test-weekly-count',
        title: 'Twice weekly',
        startDate: DateTime(2026, 6, 1), // Monday
        endDate: DateTime(2026, 6, 1, 23, 59),
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          daysOfWeek: [0, 2], // Monday and Wednesday
          maxOccurrences: 3,
        ),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 1)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 3)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 8)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 10)), false);
    });

    test('weekly recurrence defaults to the event start weekday', () {
      final event = CalendarEvent(
        id: 'test-weekday',
        title: 'Wednesday',
        startDate: DateTime(2026, 6, 3),
        endDate: DateTime(2026, 6, 3, 23, 59),
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
        ),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 10)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 11)), false);
    });

    test('recurring multi-day events cover each occurrence span', () {
      final event = CalendarEvent(
        id: 'test-span',
        title: 'Trip',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 3, 23, 59),
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
        ),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 2)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 4)), false);
      expect(event.occursOnDate(DateTime(2026, 6, 9)), true);
    });

    test('occursOnDate with max occurrences', () {
      final event = CalendarEvent(
        id: 'test-5',
        title: 'Capped',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.daily,
          maxOccurrences: 3,
        ),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 1)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 3)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 4)), false);
    });

    test('occursOnDate with end date', () {
      final event = CalendarEvent(
        id: 'test-6',
        title: 'End dated',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
        recurrenceRule: RecurrenceRule(
          frequency: RecurrenceFrequency.daily,
          endDate: DateTime(2026, 6, 5),
        ),
      );

      expect(event.occursOnDate(DateTime(2026, 6, 5)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 6)), false);
    });

    test('supports 12-hour and 24-hour display formats', () {
      final event = CalendarEvent(
        id: 'test-format',
        title: 'Format',
        startDate: DateTime(2026, 6, 1, 13, 5),
        endDate: DateTime(2026, 6, 1, 14, 35),
      );

      expect(event.formattedTimeRangeFor(use24Hour: true), '13:05 – 14:35');
      expect(
          event.formattedTimeRangeFor(use24Hour: false), '1:05 PM – 2:35 PM');
    });

    test('all-day multi-day events are identified correctly', () {
      final event = CalendarEvent(
        id: 'test-all-day',
        title: 'Trip',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 3, 23, 59),
        isAllDay: true,
      );

      expect(event.isMultiDay, true);
    });

    test('all-day event dates are normalized to calendar days', () {
      final event = CalendarEvent(
        id: 'normalized-all-day',
        title: 'Holiday',
        startDate: DateTime(2026, 6, 1, 23, 45),
        endDate: DateTime(2026, 6, 3, 22, 10),
        isAllDay: true,
      );

      expect(event.startDate, DateTime(2026, 6, 1));
      expect(event.endDate, DateTime(2026, 6, 3));
    });
  });

  group('RecurrenceRule', () {
    test('monthly occurrence counts skip months without the selected day', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        maxOccurrences: 3,
      );
      final start = DateTime(2026, 1, 31);
      expect(rule.occursOnDate(DateTime(2026, 3, 31), start), isTrue);
      expect(rule.occursOnDate(DateTime(2026, 5, 31), start), isTrue);
      expect(rule.occursOnDate(DateTime(2026, 7, 31), start), isFalse);
    });

    test('leap-day recurrence counts only leap years', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.yearly,
        maxOccurrences: 2,
      );
      final start = DateTime(2096, 2, 29);
      expect(rule.occursOnDate(DateTime(2104, 2, 29), start), isTrue);
      expect(rule.occursOnDate(DateTime(2108, 2, 29), start), isFalse);
    });

    test('serialization round-trip', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        daysOfWeek: [0, 2, 4],
        endDate: DateTime(2026, 12, 31),
      );

      final json = rule.toJson();
      final restored = RecurrenceRule.fromJson(json);

      expect(restored.frequency, rule.frequency);
      expect(restored.daysOfWeek, rule.daysOfWeek);
      expect(restored.endDate, rule.endDate);
    });

    test('displayText', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
      );
      expect(rule.displayText, 'Daily');

      const rule2 = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        daysOfWeek: [0, 4],
      );
      expect(rule2.displayText, contains('Mon'));
      expect(rule2.displayText, contains('Fri'));
    });
  });

  group('ICalService', () {
    test('round-trips an all-day event with an exclusive end date', () {
      final event = CalendarEvent(
        id: 'ical-day',
        title: 'Holiday',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 3),
        isAllDay: true,
      );

      final restored = ICalService.import(ICalService.export([event])).single;

      expect(restored.startDate, DateTime(2026, 6, 1));
      expect(restored.endDate, DateTime(2026, 6, 3));
      expect(restored.isAllDay, true);
    });

    test('imports date-only recurrence end dates', () {
      const ics = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
UID:date-rule
DTSTART;VALUE=DATE:20260601
DTEND;VALUE=DATE:20260602
SUMMARY:Daily
RRULE:FREQ=DAILY;UNTIL=20260605
END:VEVENT
END:VCALENDAR''';

      final event = ICalService.import(ics).single;

      expect(event.recurrenceRule?.endDate, DateTime(2026, 6, 5));
      expect(event.occursOnDate(DateTime(2026, 6, 5)), true);
      expect(event.occursOnDate(DateTime(2026, 6, 6)), false);
    });

    test('converts UTC timed imports to the device local timezone', () {
      const ics = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
UID:utc-event
DTSTART:20260601T120000Z
DTEND:20260601T130000Z
SUMMARY:UTC event
END:VEVENT
END:VCALENDAR''';

      final event = ICalService.import(ics).single;

      expect(event.startDate, DateTime.utc(2026, 6, 1, 12).toLocal());
      expect(event.endDate, DateTime.utc(2026, 6, 1, 13).toLocal());
    });

    test('honors an IANA TZID on timed imports', () {
      tz_data.initializeTimeZones();
      const ics = '''BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
UID:tzid-event
DTSTART;TZID=America/New_York:20260601T120000
DTEND;TZID=America/New_York:20260601T130000
SUMMARY:New York event
END:VEVENT
END:VCALENDAR''';

      final event = ICalService.import(ics).single;
      final expected = tz.TZDateTime(
        tz.getLocation('America/New_York'),
        2026,
        6,
        1,
        12,
      ).toLocal();

      expect(event.startDate, expected);
    });

    test('recurring reminder IDs remain stable and distinct by slot', () {
      final first = CalendarNotificationService.notificationIdFor('event', 0);
      final second = CalendarNotificationService.notificationIdFor('event', 1);

      expect(first, isNot(second));
      expect(
        CalendarNotificationService.notificationIdFor('event', 0),
        first,
      );
    });
  });

  group('CalendarStorageService', () {
    test('loading a fresh calendar leaves events and storage empty', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = EventProvider();
      addTearDown(provider.dispose);

      await provider.loadEvents();

      expect(provider.events, isEmpty);
      expect(
          (await SharedPreferences.getInstance())
              .containsKey('calendar_events'),
          isFalse);
    });

    test('preserves an unversioned valid snapshot and versions it', () async {
      final event = CalendarEvent(
        id: 'stored',
        title: 'Keep me',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
      );
      SharedPreferences.setMockInitialValues({
        'calendar_events': jsonEncode([event.toJson()]),
      });

      final restored = await CalendarStorageService().loadEvents();

      expect(restored.map((item) => item.id), ['stored']);
    });

    test('writes the schema marker with newly saved events', () async {
      SharedPreferences.setMockInitialValues({});
      final event = CalendarEvent(
        id: 'new',
        title: 'New event',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
      );

      final storage = CalendarStorageService();
      await storage.saveEvents([event]);
      final restored = await storage.loadEvents();

      expect(restored.single.id, 'new');
    });

    test('clearAllEvents writes an empty snapshot after queued saves',
        () async {
      SharedPreferences.setMockInitialValues({});
      final provider = EventProvider();
      final event = CalendarEvent(
        id: 'queued',
        title: 'Queued event',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
      );

      await provider.loadEvents();
      await provider.addEvent(event);
      await provider.clearAllEvents();

      expect(await CalendarStorageService().loadEvents(), isEmpty);
      provider.dispose();
    });

    test('an edit during startup preserves previously stored events', () async {
      SharedPreferences.setMockInitialValues({});
      final loadCompleter = Completer<List<CalendarEvent>>();
      final storage = _DelayedCalendarStorage(loadCompleter);
      final provider = EventProvider(storageService: storage);
      final event = CalendarEvent(
        id: 'edited-during-load',
        title: 'Keep this edit',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 23, 59),
      );

      final existing = CalendarEvent(
        id: 'existing',
        title: 'Existing event',
        startDate: DateTime(2026, 6, 2),
        endDate: DateTime(2026, 6, 2, 23, 59),
      );
      final loading = provider.loadEvents();
      final adding = provider.addEvent(event);
      loadCompleter.complete(<CalendarEvent>[existing]);
      await loading;
      await adding;

      expect(provider.getEventById(event.id)?.title, 'Keep this edit');
      expect(provider.getEventById(existing.id)?.title, 'Existing event');
      expect((await CalendarStorageService().loadEvents()).map((e) => e.id),
          containsAll([existing.id, event.id]));
      provider.dispose();
    });

    test('unreadable saved data is not overwritten by edits or clear',
        () async {
      const original = '{invalid json';
      SharedPreferences.setMockInitialValues({'calendar_events': original});
      final provider = EventProvider();
      await provider.loadEvents();
      expect(provider.storageReadFailed, isTrue);
      expect(provider.lastStorageError, isNotNull);
      await provider.addEvent(CalendarEvent(
        id: 'new',
        title: 'New',
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2026, 6, 1, 1),
      ));
      await provider.clearAllEvents();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('calendar_events'), original);
      final recovered = CalendarEvent(
        id: 'recovered',
        title: 'Recovered event',
        startDate: DateTime(2026, 6, 2),
        endDate: DateTime(2026, 6, 2, 1),
      );
      await CalendarStorageService().saveEvents([recovered]);
      await provider.retryStorage();
      expect(provider.storageReadFailed, isFalse);
      expect(provider.lastStorageError, isNull);
      expect(provider.events.single.id, recovered.id);
      provider.dispose();
    });

    test('future storage schema is protected from older app writes', () async {
      SharedPreferences.setMockInitialValues({
        'calendar_events': '[]',
        'calendar_storage_schema': 99,
      });
      final provider = EventProvider();
      await provider.loadEvents();
      expect(provider.storageReadFailed, isTrue);
      await provider.clearAllEvents();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('calendar_storage_schema'), 99);
      provider.dispose();
    });
  });
}

class _DelayedCalendarStorage extends CalendarStorageService {
  _DelayedCalendarStorage(this.loadCompleter);

  final Completer<List<CalendarEvent>> loadCompleter;

  @override
  Future<List<CalendarEvent>> loadEvents() => loadCompleter.future;
}
