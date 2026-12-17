import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/calendar_event.dart';
import '../models/recurrence_rule.dart';
import '../models/event_category.dart';
import '../models/task_priority.dart';

class ICalService {
  static bool _timeZonesInitialized = false;

  static String export(List<CalendarEvent> events) {
    final b = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//Calendar//EN')
      ..writeln('CALSCALE:GREGORIAN');
    for (final e in events) {
      b
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:${e.id}')
        ..writeln('DTSTAMP:${_toIcal(e.createdAt)}')
        ..writeln(e.isAllDay
            ? 'DTSTART;VALUE=DATE:${_toIcalDate(e.startDate)}'
            : 'DTSTART:${_toIcal(e.startDate)}')
        ..writeln(e.isAllDay
            ? 'DTEND;VALUE=DATE:${_toIcalDate(e.endDate.add(const Duration(days: 1)))}'
            : 'DTEND:${_toIcal(e.endDate)}')
        ..writeln('SUMMARY:${_esc(e.title)}');
      if (e.description != null && e.description!.isNotEmpty) {
        b.writeln('DESCRIPTION:${_esc(e.description!)}');
      }
      if (e.location != null && e.location!.isNotEmpty) {
        b.writeln('LOCATION:${_esc(e.location!)}');
      }
      if (e.recurrenceRule != null) {
        b.writeln('RRULE:${_formatRrule(e.recurrenceRule!)}');
      }
      b.writeln('CATEGORIES:${e.category.name}');
      if (e.isTask) b.writeln('X-ZENITH-TYPE:TASK');
      if (e.isCompleted) b.writeln('STATUS:COMPLETED');
      if (e.customColor != null) {
        b.writeln('X-ZENITH-COLOR:${_toHex(e.customColor!)}');
      }
      if (e.isTask) {
        b.writeln('X-ZENITH-PRIORITY:${e.taskPriority.index}');
      }
      b.writeln('END:VEVENT');
    }
    b.writeln('END:VCALENDAR');
    return b.toString();
  }

  static List<CalendarEvent> import(String ics) {
    final events = <CalendarEvent>[];
    final lines = ics.split(RegExp(r'\r?\n'));
    String? uid, summary, description, location, categories;
    DateTime? dtStart, dtEnd;
    String? rrule;
    bool isAllDay = false;
    bool isTask = false;
    bool isCompleted = false;
    int? taskPriority;
    Color? customColor;
    for (final line in lines) {
      if (line.startsWith('BEGIN:VEVENT')) {
        uid = summary = description = location = categories = rrule = null;
        dtStart = dtEnd = null;
        isAllDay = false;
        isTask = false;
        isCompleted = false;
        taskPriority = null;
        customColor = null;
      } else if (line.startsWith('END:VEVENT')) {
        if (summary != null && dtStart != null && dtEnd != null) {
          events.add(CalendarEvent(
            id: uid ?? 'ical-${DateTime.now().microsecondsSinceEpoch}',
            title: summary,
            description: description,
            location: location,
            startDate: dtStart,
            endDate: dtEnd,
            isAllDay: isAllDay,
            isTask: isTask,
            isCompleted: isCompleted,
            taskPriority: TaskPriorityExtension.fromIndex(taskPriority),
            customColor: customColor,
            category: categories != null
                ? EventCategoryExtension.fromString(categories)
                : EventCategory.other,
            recurrenceRule: rrule != null ? _parseRrule(rrule) : null,
          ));
        }
      } else if (line.startsWith('UID:')) {
        uid = line.substring(4).trim();
      } else if (line.startsWith('SUMMARY:')) {
        summary = _unesc(line.substring(8).trim());
      } else if (line.startsWith('DESCRIPTION:')) {
        description = _unesc(line.substring(12).trim());
      } else if (line.startsWith('LOCATION:')) {
        location = _unesc(line.substring(9).trim());
      } else if (line.startsWith('CATEGORIES:')) {
        categories = line.substring(10).trim();
      } else if (line.startsWith('X-ZENITH-TYPE:')) {
        isTask = line.substring(14).trim().toUpperCase() == 'TASK';
      } else if (line.startsWith('X-ZENITH-PRIORITY:')) {
        taskPriority = int.tryParse(line.substring(18).trim());
      } else if (line.startsWith('X-ZENITH-COLOR:')) {
        customColor = _parseColor(line.substring(15).trim());
      } else if (line.startsWith('STATUS:')) {
        isCompleted = line.substring(7).trim().toUpperCase() == 'COMPLETED';
      } else if (line.startsWith('DTSTART')) {
        isAllDay = line
            .substring(0, line.indexOf(':'))
            .toUpperCase()
            .contains('VALUE=DATE');
        dtStart = _parseDateTime(line);
      } else if (line.startsWith('DTEND')) {
        final parsedEnd = _parseDateTime(line);
        dtEnd = line
                    .substring(0, line.indexOf(':'))
                    .toUpperCase()
                    .contains('VALUE=DATE') &&
                parsedEnd != null
            ? parsedEnd.subtract(const Duration(days: 1))
            : parsedEnd;
      } else if (line.startsWith('RRULE:')) {
        rrule = line.substring(6).trim();
      }
    }
    return events;
  }

  static String _toIcal(DateTime d) {
    final utc = d.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}${utc.month.toString().padLeft(2, '0')}${utc.day.toString().padLeft(2, '0')}T${utc.hour.toString().padLeft(2, '0')}${utc.minute.toString().padLeft(2, '0')}${utc.second.toString().padLeft(2, '0')}Z';
  }

  static String _toIcalDate(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
  }

  static DateTime? _parseDateTime(String line) {
    final colon = line.indexOf(':');
    if (colon == -1) return null;
    final raw = line.substring(colon + 1).trim();
    try {
      final rawParameters = line.substring(0, colon);
      final parameters = rawParameters.toUpperCase();
      if (parameters.contains('VALUE=DATE') && raw.length >= 8) {
        return DateTime(
          int.parse(raw.substring(0, 4)),
          int.parse(raw.substring(4, 6)),
          int.parse(raw.substring(6, 8)),
        );
      }
      final value = raw.endsWith('Z') ? raw.substring(0, raw.length - 1) : raw;
      if (value.length == 8) {
        return DateTime(
          int.parse(value.substring(0, 4)),
          int.parse(value.substring(4, 6)),
          int.parse(value.substring(6, 8)),
        );
      }
      if (value.length >= 15 && value[8] == 'T') {
        final year = int.parse(value.substring(0, 4));
        final month = int.parse(value.substring(4, 6));
        final day = int.parse(value.substring(6, 8));
        final hour = int.parse(value.substring(9, 11));
        final minute = int.parse(value.substring(11, 13));
        final second = int.parse(value.substring(13, 15));
        final timezoneMatch = RegExp(
          r'TZID="?([^";:]+)"?',
          caseSensitive: false,
        ).firstMatch(rawParameters);
        final timezoneId = timezoneMatch?.group(1);
        if (timezoneId != null && timezoneId.isNotEmpty && !raw.endsWith('Z')) {
          try {
            if (!_timeZonesInitialized) {
              tz_data.initializeTimeZones();
              _timeZonesInitialized = true;
            }
            final location = tz.getLocation(timezoneId);
            return tz.TZDateTime(
              location,
              year,
              month,
              day,
              hour,
              minute,
              second,
            ).toLocal();
          } catch (_) {
            // Unknown TZIDs are treated as device-local wall-clock values.
          }
        }
        return raw.endsWith('Z')
            ? DateTime.utc(year, month, day, hour, minute, second).toLocal()
            : DateTime(year, month, day, hour, minute, second);
      }
      return DateTime.parse(raw);
    } catch (_) {
      return null;
    }
  }

  static String _esc(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll(',', r'\,')
      .replaceAll(';', r'\;')
      .replaceAll('\n', r'\n');
  static String _unesc(String s) => s
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\,', ',')
      .replaceAll(r'\;', ';')
      .replaceAll(r'\\', r'\');

  static String _toHex(Color color) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    return rgb.toRadixString(16).padLeft(6, '0').toUpperCase();
  }

  static Color? _parseColor(String value) {
    final normalized = value.trim().replaceAll('#', '');
    final parsed = int.tryParse(normalized, radix: 16);
    if (parsed == null) return null;
    return Color(0xFF000000 | (parsed & 0x00FFFFFF));
  }

  static String _formatRrule(RecurrenceRule r) {
    final parts = <String>[];
    switch (r.frequency) {
      case RecurrenceFrequency.daily:
        parts.add('FREQ=DAILY');
      case RecurrenceFrequency.weekly:
        parts.add('FREQ=WEEKLY');
      case RecurrenceFrequency.biweekly:
        parts.add('FREQ=WEEKLY;INTERVAL=2');
      case RecurrenceFrequency.monthly:
        parts.add('FREQ=MONTHLY');
      case RecurrenceFrequency.yearly:
        parts.add('FREQ=YEARLY');
    }
    if (r.daysOfWeek != null && r.daysOfWeek!.isNotEmpty) {
      final days = r.daysOfWeek!
          .map((d) => 'MO,TU,WE,TH,FR,SA,SU'.split(',')[d % 7])
          .join(',');
      parts.add('BYDAY=$days');
    }
    if (r.endDate != null) parts.add('UNTIL=${_toIcal(r.endDate!)}');
    if (r.maxOccurrences != null) parts.add('COUNT=${r.maxOccurrences}');
    return parts.join(';');
  }

  static RecurrenceRule? _parseRrule(String r) {
    try {
      final parts = r.split(';');
      RecurrenceFrequency freq = RecurrenceFrequency.daily;
      List<int>? days;
      DateTime? until;
      int? count;
      for (final p in parts) {
        final pair = p.split('=');
        final k = pair[0];
        final v = pair.length > 1 ? pair[1] : '';
        if (k == 'FREQ') {
          switch (v) {
            case 'DAILY':
              freq = RecurrenceFrequency.daily;
              break;
            case 'WEEKLY':
              freq = parts.any((q) => q == 'INTERVAL=2')
                  ? RecurrenceFrequency.biweekly
                  : RecurrenceFrequency.weekly;
              break;
            case 'MONTHLY':
              freq = RecurrenceFrequency.monthly;
              break;
            case 'YEARLY':
              freq = RecurrenceFrequency.yearly;
              break;
          }
        } else if (k == 'BYDAY') {
          days = v.split(',').map((s) {
            switch (s) {
              case 'MO':
                return 0;
              case 'TU':
                return 1;
              case 'WE':
                return 2;
              case 'TH':
                return 3;
              case 'FR':
                return 4;
              case 'SA':
                return 5;
              case 'SU':
                return 6;
            }
            return 0;
          }).toList();
        } else if (k == 'UNTIL') {
          if (v.isNotEmpty) until = _parseDateTime('DTSTART:$v');
        } else if (k == 'COUNT') {
          count = int.tryParse(v);
        }
      }
      return RecurrenceRule(
          frequency: freq,
          daysOfWeek: days,
          endDate: until,
          maxOccurrences: count);
    } catch (e) {
      debugPrint('Rrule parse error: $e');
      return null;
    }
  }
}
