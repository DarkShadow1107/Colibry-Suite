enum CalendarViewMode {
  month,
  week,
  day,
  agenda,
  tasks,
}

extension CalendarViewModeExtension on CalendarViewMode {
  String get displayName {
    switch (this) {
      case CalendarViewMode.month:
        return 'Month';
      case CalendarViewMode.week:
        return 'Week';
      case CalendarViewMode.day:
        return 'Day';
      case CalendarViewMode.agenda:
        return 'Agenda';
      case CalendarViewMode.tasks:
        return 'Tasks';
    }
  }
}
