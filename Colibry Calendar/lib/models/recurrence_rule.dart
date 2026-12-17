enum RecurrenceFrequency {
  daily,
  weekly,
  biweekly,
  monthly,
  yearly,
}

class RecurrenceRule {
  final RecurrenceFrequency frequency;
  final List<int>? daysOfWeek;
  final DateTime? endDate;
  final int? maxOccurrences;

  const RecurrenceRule({
    required this.frequency,
    this.daysOfWeek,
    this.endDate,
    this.maxOccurrences,
  });

  bool occursOnDate(DateTime date, DateTime eventStart) {
    final checkDate = _dateOnly(date);
    final startDate = _dateOnly(eventStart);

    if (checkDate.isBefore(startDate)) return false;

    if (endDate != null) {
      final end = _dateOnly(endDate!);
      if (checkDate.isAfter(end)) return false;
    }
    if (maxOccurrences != null && maxOccurrences! <= 0) return false;

    final matches = switch (frequency) {
      RecurrenceFrequency.daily => true,
      RecurrenceFrequency.weekly => _matchesWeekly(checkDate, startDate, 1),
      RecurrenceFrequency.biweekly => _matchesWeekly(checkDate, startDate, 2),
      RecurrenceFrequency.monthly => checkDate.day == startDate.day,
      RecurrenceFrequency.yearly =>
        checkDate.month == startDate.month && checkDate.day == startDate.day,
    };
    if (!matches) return false;

    if (maxOccurrences == null) return true;
    return _occurrenceNumber(checkDate, startDate) <= maxOccurrences!;
  }

  bool _matchesWeekly(DateTime date, DateTime start, int intervalWeeks) {
    final daysSinceStart = date.difference(start).inDays;
    final week = daysSinceStart ~/ 7;
    if (week % intervalWeeks != 0) return false;

    return _selectedWeekdays(start).contains(date.weekday - 1);
  }

  Set<int> _selectedWeekdays(DateTime start) {
    final selected = (daysOfWeek ?? const <int>[])
        .where((day) => day >= 0 && day <= 6)
        .toSet();
    return selected.isEmpty ? {start.weekday - 1} : selected;
  }

  int _occurrenceNumber(DateTime date, DateTime start) {
    switch (frequency) {
      case RecurrenceFrequency.daily:
        return date.difference(start).inDays + 1;
      case RecurrenceFrequency.weekly:
      case RecurrenceFrequency.biweekly:
        final interval = frequency == RecurrenceFrequency.weekly ? 7 : 14;
        final elapsedDays = date.difference(start).inDays;
        final weekdays = _selectedWeekdays(start);
        final dayInCycle = elapsedDays % interval;
        final daysInCurrentWeek = weekdays.where(
            (weekday) => (weekday - (start.weekday - 1)) % 7 <= dayInCycle);
        return (elapsedDays ~/ interval) * weekdays.length +
            daysInCurrentWeek.length;
      case RecurrenceFrequency.monthly:
        final elapsedMonths =
            (date.year - start.year) * 12 + date.month - start.month;
        if (start.day <= 28) return elapsedMonths + 1;
        var count = 0;
        for (var offset = 0; offset <= elapsedMonths; offset++) {
          final lastDay = DateTime.utc(start.year, start.month + offset + 1, 0);
          if (start.day <= lastDay.day) count++;
          if (count > maxOccurrences!) break;
        }
        return count;
      case RecurrenceFrequency.yearly:
        if (start.month == DateTime.february && start.day == 29) {
          return _leapYearsThrough(date.year) -
              _leapYearsThrough(start.year - 1);
        }
        return date.year - start.year + 1;
    }
  }

  int _leapYearsThrough(int year) => year ~/ 4 - year ~/ 100 + year ~/ 400;

  static DateTime _dateOnly(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  String get displayText {
    String base;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        base = 'Daily';
        break;
      case RecurrenceFrequency.weekly:
        base = 'Weekly';
        if (daysOfWeek != null && daysOfWeek!.isNotEmpty) {
          final dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
          final names = daysOfWeek!
              .where((day) => day >= 0 && day < dayNames.length)
              .map((day) => dayNames[day])
              .join(', ');
          if (names.isNotEmpty) base += ' ($names)';
        }
        break;
      case RecurrenceFrequency.biweekly:
        base = 'Bi-weekly';
        break;
      case RecurrenceFrequency.monthly:
        base = 'Monthly';
        break;
      case RecurrenceFrequency.yearly:
        base = 'Yearly';
        break;
    }
    if (maxOccurrences != null) {
      base += ' (${maxOccurrences}x)';
    } else if (endDate != null) {
      base += ' (until ${endDate!.day}/${endDate!.month}/${endDate!.year})';
    }
    return base;
  }

  Map<String, dynamic> toJson() {
    return {
      'frequency': frequency.index,
      'daysOfWeek': daysOfWeek,
      'endDate': endDate?.toIso8601String(),
      'maxOccurrences': maxOccurrences,
    };
  }

  factory RecurrenceRule.fromJson(Map<String, dynamic> json) {
    final rule = tryFromJson(json);
    if (rule == null) throw const FormatException('Invalid recurrence rule');
    return rule;
  }

  static RecurrenceRule? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final rawFrequency = json['frequency'];
    final frequency = rawFrequency is num ? rawFrequency.toInt() : null;
    if (frequency == null ||
        frequency < 0 ||
        frequency >= RecurrenceFrequency.values.length) {
      return null;
    }

    List<int>? days;
    final rawDays = json['daysOfWeek'];
    if (rawDays is List) {
      days = rawDays
          .whereType<num>()
          .map((day) => day.toInt())
          .where((day) => day >= 0 && day <= 6)
          .toSet()
          .toList()
        ..sort();
      if (days.isEmpty) days = null;
    }

    DateTime? endDate;
    final rawEndDate = json['endDate'];
    if (rawEndDate is String && rawEndDate.isNotEmpty) {
      endDate = DateTime.tryParse(rawEndDate);
      if (endDate == null) return null;
    }

    final rawCount = json['maxOccurrences'];
    final maxOccurrences = rawCount is num ? rawCount.toInt() : null;
    if (rawCount != null && (maxOccurrences == null || maxOccurrences <= 0)) {
      return null;
    }

    return RecurrenceRule(
      frequency: RecurrenceFrequency.values[frequency],
      daysOfWeek: days,
      endDate: endDate,
      maxOccurrences: maxOccurrences,
    );
  }

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    List<int>? daysOfWeek,
    DateTime? endDate,
    int? maxOccurrences,
    bool clearDaysOfWeek = false,
    bool clearEndDate = false,
    bool clearMaxOccurrences = false,
  }) {
    return RecurrenceRule(
      frequency: frequency ?? this.frequency,
      daysOfWeek: clearDaysOfWeek ? null : (daysOfWeek ?? this.daysOfWeek),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      maxOccurrences:
          clearMaxOccurrences ? null : (maxOccurrences ?? this.maxOccurrences),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecurrenceRule &&
          frequency == other.frequency &&
          _listEquals(daysOfWeek, other.daysOfWeek) &&
          endDate == other.endDate &&
          maxOccurrences == other.maxOccurrences;

  @override
  int get hashCode =>
      Object.hash(frequency, daysOfWeek, endDate, maxOccurrences);

  static bool _listEquals<T>(List<T>? a, List<T>? b) {
    if (a == null) return b == null;
    if (b == null || a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
