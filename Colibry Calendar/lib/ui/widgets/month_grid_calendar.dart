import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../models/calendar_event.dart';
import 'event_card.dart';

class MonthGridCalendar extends StatelessWidget {
  final void Function(CalendarEvent)? onEventTap;
  final VoidCallback? onAddEvent;

  const MonthGridCalendar({
    super.key,
    this.onEventTap,
    this.onAddEvent,
  });

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarProvider>();
    final eventProvider = context.watch<EventProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: SingleChildScrollView(
          child: Container(
            decoration: BoxDecoration(
              color: theme.glass,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: theme.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: theme.background.withAlpha(180),
                  blurRadius: 30,
                  spreadRadius: -5,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(calendarProvider, theme, context),
                TableCalendar<CalendarEvent>(
                  firstDay: CalendarProvider.firstSupportedDate,
                  lastDay: CalendarProvider.lastSupportedDate,
                  focusedDay: calendarProvider.focusedDate,
                  selectedDayPredicate: (day) =>
                      isSameDay(calendarProvider.selectedDate, day),
                  onDaySelected: (selectedDay, focusedDay) {
                    calendarProvider.setSelectedDate(selectedDay);
                    calendarProvider.setFocusedDate(focusedDay);
                  },
                  onPageChanged: (focusedDay) {
                    calendarProvider.setFocusedDate(focusedDay);
                  },
                  calendarFormat: CalendarFormat.month,
                  availableCalendarFormats: const {
                    CalendarFormat.month: 'Month',
                  },
                  headerVisible: false,
                  weekNumbersVisible: themeSettings.showWeekNumbers,
                  daysOfWeekHeight: 28,
                  rowHeight: 52,
                  eventLoader: (day) => eventProvider.getEventsForDate(day),
                  daysOfWeekStyle: DaysOfWeekStyle(
                    weekdayStyle: ZenithTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                    ),
                    weekendStyle: ZenithTextStyles.labelSmall.copyWith(
                      color: Colors.redAccent.withAlpha(180),
                    ),
                    dowTextFormatter: (date, locale) => DateFormat('E')
                        .format(date)
                        .substring(0, 2)
                        .toUpperCase(),
                  ),
                  calendarStyle: CalendarStyle(
                    cellMargin: const EdgeInsets.all(1.5),
                    defaultTextStyle: ZenithTextStyles.bodyMedium,
                    weekendTextStyle: ZenithTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textSecondary,
                    ),
                    outsideTextStyle: ZenithTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textMuted.withAlpha(80),
                    ),
                    todayDecoration: BoxDecoration(
                      color: theme.primary.withAlpha(60),
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: ZenithTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    selectedDecoration: BoxDecoration(
                      color: theme.primary,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: ZenithTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    markerDecoration: const BoxDecoration(
                      color: Colors.transparent,
                    ),
                    markersAutoAligned: true,
                    markersMaxCount: 4,
                    markerSize: 5,
                    markerMargin: const EdgeInsets.symmetric(horizontal: 1),
                  ),
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (context, date, events) {
                      if (events.isEmpty) return const SizedBox.shrink();
                      return Positioned(
                        bottom: 6,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: events.take(4).map((e) {
                            final isToday = isSameDay(date, DateTime.now());
                            final isSelected =
                                isSameDay(date, calendarProvider.selectedDate);
                            return Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: (isToday || isSelected)
                                    ? Colors.white
                                    : e.displayColor,
                                shape: BoxShape.circle,
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    },
                    todayBuilder: (context, date, focusedDay) {
                      return _DayCell(
                        date: date,
                        isToday: true,
                        isSelected:
                            isSameDay(date, calendarProvider.selectedDate),
                        theme: theme,
                      );
                    },
                    selectedBuilder: (context, date, focusedDay) {
                      return _DayCell(
                        date: date,
                        isToday: isSameDay(date, DateTime.now()),
                        isSelected: true,
                        theme: theme,
                      );
                    },
                    defaultBuilder: (context, date, focusedDay) {
                      return _DayCell(
                        date: date,
                        isToday: false,
                        isSelected: false,
                        theme: theme,
                      );
                    },
                    outsideBuilder: (context, date, focusedDay) {
                      return _DayCell(
                        date: date,
                        isToday: false,
                        isSelected: false,
                        theme: theme,
                        isOutside: true,
                      );
                    },
                  ),
                ),
                _buildSelectedDaySummary(
                  context,
                  calendarProvider,
                  eventProvider,
                  theme,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedDaySummary(
    BuildContext context,
    CalendarProvider calendarProvider,
    EventProvider eventProvider,
    ZenithThemeColors theme,
  ) {
    final selectedDate = calendarProvider.selectedDate;
    final events = eventProvider.getEventsForDate(selectedDate);
    final formattedDate = DateFormat('EEE, MMM d').format(selectedDate);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.glassSelected,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny_outlined, size: 18, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                formattedDate.toUpperCase(),
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
              const Spacer(),
              Text(
                events.isEmpty
                    ? 'OPEN'
                    : '${events.length} EVENT${events.length == 1 ? '' : 'S'}',
                style: ZenithTextStyles.sectionLabel(theme.primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (events.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Nothing scheduled yet.',
                    style: ZenithTextStyles.bodySmall.copyWith(
                      color: theme.textMuted,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onAddEvent,
                  icon: Icon(Icons.add, size: 16, color: theme.primary),
                  label: Text(
                    'Add event',
                    style: TextStyle(color: theme.primary),
                  ),
                ),
              ],
            )
          else
            ...events.take(2).map(
                  (event) => EventCard(
                    event: event,
                    compact: true,
                    onTap: () => onEventTap?.call(event),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    CalendarProvider calendarProvider,
    ZenithThemeColors theme,
    BuildContext context,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: calendarProvider.goToPreviousMonth,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.chevron_left, size: 20, color: theme.secondary),
            ),
          ),
          GestureDetector(
            onTap: () async {
              final now = calendarProvider.focusedDate;
              final result = await showDialog<DateTime>(
                context: context,
                builder: (ctx) => _MonthYearPickerDialog(
                  initialDate: now,
                  theme: theme,
                ),
              );
              if (result != null) {
                calendarProvider.goToMonth(result.year, result.month);
              }
            },
            child: Text(
              DateFormat('MMMM yyyy').format(calendarProvider.focusedDate),
              style: ZenithTextStyles.titleSmall.copyWith(
                color: Colors.white,
              ),
            ),
          ),
          GestureDetector(
            onTap: calendarProvider.goToNextMonth,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  Icon(Icons.chevron_right, size: 20, color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final bool isToday;
  final bool isSelected;
  final ZenithThemeColors theme;
  final bool isOutside;

  const _DayCell({
    required this.date,
    required this.isToday,
    required this.isSelected,
    required this.theme,
    this.isOutside = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: isSelected
            ? theme.primary
            : (isToday ? theme.primary.withAlpha(60) : Colors.transparent),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        '${date.day}',
        style: TextStyle(
          fontSize: 14,
          fontWeight:
              (isToday || isSelected) ? FontWeight.w700 : FontWeight.w400,
          color: isSelected
              ? Colors.white
              : (isToday
                  ? Colors.white
                  : (isOutside
                      ? GlassColors.textMuted.withAlpha(80)
                      : GlassColors.textPrimary)),
          fontFamily: 'Outfit',
        ),
      ),
    );
  }
}

class _MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final ZenithThemeColors theme;

  const _MonthYearPickerDialog({
    required this.initialDate,
    required this.theme,
  });

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _selectedYear;
  late int _selectedMonth;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialDate.year;
    _selectedMonth = widget.initialDate.month;
  }

  @override
  Widget build(BuildContext context) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    return AlertDialog(
      backgroundColor: widget.theme.backgroundCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Select Month',
        style: ZenithTextStyles.titleSmall,
      ),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _selectedYear--),
                  color: widget.theme.secondary,
                ),
                Text(
                  '$_selectedYear',
                  style: ZenithTextStyles.titleMedium,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() => _selectedYear++),
                  color: widget.theme.secondary,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(12, (index) {
                final month = index + 1;
                final isSelected = month == _selectedMonth;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedMonth = month);
                    Navigator.of(context)
                        .pop(DateTime(_selectedYear, _selectedMonth, 1));
                  },
                  child: Container(
                    width: 60,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? widget.theme.primary
                          : widget.theme.glass,
                      borderRadius: BorderRadius.circular(10),
                      border: isSelected
                          ? null
                          : Border.all(color: widget.theme.border),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      months[index],
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 13,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected
                            ? Colors.white
                            : GlassColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
