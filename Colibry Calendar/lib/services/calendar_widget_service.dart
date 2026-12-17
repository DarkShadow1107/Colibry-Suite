import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../models/task_priority.dart';

class _UpcomingItem {
  final CalendarEvent event;
  final DateTime occurrenceDate;

  const _UpcomingItem(this.event, this.occurrenceDate);
}

class CalendarWidgetService {
  CalendarWidgetService._();

  static final CalendarWidgetService instance = CalendarWidgetService._();
  static const androidProvider = 'com.colibry.calendar.CalendarWidgetProvider';

  Future<void> refresh(List<CalendarEvent> events) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final upcoming = _upcomingItems(events);
      final writes = <Future<bool?>>[
        HomeWidget.saveWidgetData<String>(
          'zenith_widget_date',
          DateFormat('EEEE, d MMMM').format(DateTime.now()),
        ),
        HomeWidget.saveWidgetData<int>(
          'zenith_widget_count',
          upcoming.length,
        ),
        HomeWidget.saveWidgetData<bool>(
          'zenith_widget_empty',
          upcoming.isEmpty,
        ),
      ];

      for (var index = 0; index < 3; index++) {
        final item = index < upcoming.length ? upcoming[index] : null;
        final prefix = 'zenith_widget_event_$index';
        writes.add(
          HomeWidget.saveWidgetData<String>(
            '${prefix}_title',
            item?.event.title ?? '',
          ),
        );
        writes.add(
          HomeWidget.saveWidgetData<String>(
            '${prefix}_detail',
            item == null ? '' : _formatDetail(item),
          ),
        );
        writes.add(
          HomeWidget.saveWidgetData<String>(
            '${prefix}_color',
            item == null ? '#6B7280' : _toHex(item.event.displayColor),
          ),
        );
        writes.add(
          HomeWidget.saveWidgetData<bool>(
            '${prefix}_task',
            item?.event.isTask ?? false,
          ),
        );
        writes.add(
          HomeWidget.saveWidgetData<bool>(
            '${prefix}_completed',
            item?.event.isCompleted ?? false,
          ),
        );
      }
      await Future.wait(writes);
      await HomeWidget.updateWidget(
        qualifiedAndroidName: androidProvider,
      );
    } catch (error) {
      debugPrint('Calendar home widget could not refresh: $error');
    }
  }

  Future<bool> requestPinWidget() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported();
      if (supported == true) {
        await HomeWidget.requestPinWidget(
          qualifiedAndroidName: androidProvider,
        );
        return true;
      }
    } catch (error) {
      debugPrint('Calendar home widget could not be pinned: $error');
    }
    return false;
  }

  List<_UpcomingItem> _upcomingItems(List<CalendarEvent> events) {
    final now = DateTime.now();
    final result = <_UpcomingItem>[];
    final seen = <String>{};
    for (var offset = 0; offset <= 60; offset++) {
      final date = DateTime(now.year, now.month, now.day + offset);
      for (final event in events) {
        if (event.isCompleted ||
            !event.occursOnDate(date) ||
            !seen.add(event.id)) {
          continue;
        }
        result.add(_UpcomingItem(event, date));
      }
    }
    result.sort((a, b) {
      final date = a.occurrenceDate.compareTo(b.occurrenceDate);
      if (date != 0) return date;
      if (a.event.isTask != b.event.isTask) return a.event.isTask ? -1 : 1;
      return b.event.taskPriority.weight.compareTo(a.event.taskPriority.weight);
    });
    return result.take(3).toList();
  }

  String _formatDetail(_UpcomingItem item) {
    final event = item.event;
    final date = DateFormat('EEE, d MMM').format(item.occurrenceDate);
    if (event.isAllDay) {
      return '${event.isTask ? 'TASK · DUE ' : 'ALL DAY · '}$date';
    }
    return '$date · ${event.formattedTimeRangeFor(use24Hour: false)}';
  }

  String _toHex(Color color) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}
