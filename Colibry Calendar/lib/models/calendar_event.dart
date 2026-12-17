import 'package:flutter/material.dart';
import 'event_category.dart';
import 'recurrence_rule.dart';
import 'task_priority.dart';

class EventAttachment {
  final String id;
  final String name;
  final String type;
  final String? url;
  const EventAttachment(
      {required this.id, required this.name, required this.type, this.url});
  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'type': type, 'url': url};
  factory EventAttachment.fromJson(Map<String, dynamic> j) => EventAttachment(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        url: j['url'] as String?,
      );
}

class EventParticipant {
  final String name;
  final String? email;
  const EventParticipant({required this.name, this.email});
  Map<String, dynamic> toJson() => {'name': name, 'email': email};
  factory EventParticipant.fromJson(Map<String, dynamic> j) =>
      EventParticipant(name: j['name'] as String, email: j['email'] as String?);
}

class CalendarEvent {
  final String id;
  String title;
  String? description;
  String? location;
  DateTime startDate;
  DateTime endDate;
  bool isAllDay;
  bool isTask;
  bool isCompleted;
  TaskPriority taskPriority;
  EventCategory category;
  Color? customColor;
  RecurrenceRule? recurrenceRule;
  List<EventAttachment> attachments;
  List<EventParticipant> participants;
  int reminderMinutes;
  final DateTime createdAt;
  DateTime updatedAt;

  CalendarEvent({
    required this.id,
    required this.title,
    this.description,
    this.location,
    required DateTime startDate,
    required DateTime endDate,
    bool isAllDay = false,
    this.isTask = false,
    this.isCompleted = false,
    this.taskPriority = TaskPriority.medium,
    this.category = EventCategory.other,
    this.customColor,
    this.recurrenceRule,
    this.attachments = const [],
    this.participants = const [],
    this.reminderMinutes = 15,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : startDate = isAllDay
            ? DateTime(startDate.year, startDate.month, startDate.day)
            : startDate,
        endDate = isAllDay
            ? DateTime(endDate.year, endDate.month, endDate.day)
            : endDate,
        // ignore: prefer_initializing_formals
        isAllDay = isAllDay,
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get hasRecurrence => recurrenceRule != null;

  bool get isMultiDay => !(startDate.year == endDate.year &&
      startDate.month == endDate.month &&
      startDate.day == endDate.day);

  Color get displayColor => customColor ?? category.color;

  String get itemTypeLabel => isTask ? 'Task' : 'Event';

  bool occursOnDate(DateTime date) {
    final checkDate = DateTime.utc(date.year, date.month, date.day);
    final startDay =
        DateTime.utc(startDate.year, startDate.month, startDate.day);
    final endDay = DateTime.utc(endDate.year, endDate.month, endDate.day);

    if (hasRecurrence) {
      final durationDays = endDay.difference(startDay).inDays.clamp(0, 3660);
      for (var offset = 0; offset <= durationDays; offset++) {
        final occurrenceStart = checkDate.subtract(Duration(days: offset));
        if (recurrenceRule!.occursOnDate(occurrenceStart, startDate)) {
          return true;
        }
      }
      return false;
    }

    if (!checkDate.isBefore(startDay) && !checkDate.isAfter(endDay)) {
      return true;
    }

    return false;
  }

  String get timeDisplay {
    if (isAllDay) return 'All day';
    return timeDisplayFor();
  }

  String timeDisplayFor({bool use24Hour = true}) {
    if (isAllDay) return isTask ? 'Due all day' : 'All day';
    final start = _formatClock(startDate, use24Hour);
    final end = _formatClock(endDate, use24Hour);
    if (isTask) return 'Due $start';
    return '$start - $end';
  }

  String get formattedTimeRange {
    if (isAllDay) return 'All day';
    return formattedTimeRangeFor();
  }

  String formattedTimeRangeFor({bool use24Hour = true}) {
    if (isAllDay) return isTask ? 'Due all day' : 'All day';
    final start = _formatClock(startDate, use24Hour);
    final end = _formatClock(endDate, use24Hour);
    if (isTask) return 'Due $start';
    return '$start – $end';
  }

  String _formatClock(DateTime date, bool use24Hour) {
    if (use24Hour) {
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    final hourValue = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final hour = hourValue.toString();
    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $suffix';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'location': location,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'isAllDay': isAllDay,
      'isTask': isTask,
      'isCompleted': isCompleted,
      'taskPriority': taskPriority.index,
      'category': category.name,
      'customColor': customColor?.toARGB32(),
      'recurrenceRule': recurrenceRule?.toJson(),
      'attachments': attachments.map((a) => a.toJson()).toList(),
      'participants': participants.map((p) => p.toJson()).toList(),
      'reminderMinutes': reminderMinutes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      location: json['location'] as String?,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      isAllDay: json['isAllDay'] as bool? ?? false,
      isTask: json['isTask'] as bool? ?? false,
      isCompleted: json['isCompleted'] as bool? ?? false,
      taskPriority: TaskPriorityExtension.fromIndex(
        (json['taskPriority'] as num?)?.toInt(),
      ),
      category: EventCategoryExtension.fromString(
          json['category'] as String? ?? 'other'),
      customColor: json['customColor'] != null
          ? Color(json['customColor'] as int)
          : null,
      recurrenceRule: json['recurrenceRule'] != null
          ? RecurrenceRule.fromJson(
              json['recurrenceRule'] as Map<String, dynamic>)
          : null,
      attachments: (json['attachments'] as List?)
              ?.map((a) => EventAttachment.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
      participants: (json['participants'] as List?)
              ?.map((p) => EventParticipant.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
      reminderMinutes: (json['reminderMinutes'] as num?)?.toInt() ?? 15,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  CalendarEvent copyWith({
    String? id,
    String? title,
    String? description,
    String? location,
    DateTime? startDate,
    DateTime? endDate,
    bool? isAllDay,
    bool? isTask,
    bool? isCompleted,
    TaskPriority? taskPriority,
    EventCategory? category,
    Color? customColor,
    bool clearCustomColor = false,
    RecurrenceRule? recurrenceRule,
    List<EventAttachment>? attachments,
    List<EventParticipant>? participants,
    int? reminderMinutes,
    bool clearRecurrence = false,
  }) {
    return CalendarEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isAllDay: isAllDay ?? this.isAllDay,
      isTask: isTask ?? this.isTask,
      isCompleted: isCompleted ?? this.isCompleted,
      taskPriority: taskPriority ?? this.taskPriority,
      category: category ?? this.category,
      customColor: clearCustomColor ? null : (customColor ?? this.customColor),
      recurrenceRule:
          clearRecurrence ? null : (recurrenceRule ?? this.recurrenceRule),
      attachments: attachments ?? this.attachments,
      participants: participants ?? this.participants,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is CalendarEvent && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
