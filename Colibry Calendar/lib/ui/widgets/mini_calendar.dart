import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:provider/provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/text_styles.dart';

class MiniCalendar extends StatelessWidget {
  final VoidCallback? onDateSelected;

  const MiniCalendar({super.key, this.onDateSelected});

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarProvider>();
    final eventProvider = context.watch<EventProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.glass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () => calendarProvider.goToPreviousMonth(),
                child: Icon(Icons.chevron_left,
                    size: 18, color: theme.textSecondary),
              ),
              Text(
                _formatMonthYear(calendarProvider.focusedDate),
                style: ZenithTextStyles.labelLarge,
              ),
              GestureDetector(
                onTap: () => calendarProvider.goToNextMonth(),
                child: Icon(Icons.chevron_right,
                    size: 18, color: theme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TableCalendar(
            firstDay: CalendarProvider.firstSupportedDate,
            lastDay: CalendarProvider.lastSupportedDate,
            focusedDay: calendarProvider.focusedDate,
            selectedDayPredicate: (day) =>
                isSameDay(calendarProvider.selectedDate, day),
            onDaySelected: (selectedDay, focusedDay) {
              calendarProvider.setSelectedDate(selectedDay);
              calendarProvider.setFocusedDate(focusedDay);
              onDateSelected?.call();
            },
            onPageChanged: (focusedDay) {
              calendarProvider.setFocusedDate(focusedDay);
            },
            calendarFormat: CalendarFormat.month,
            availableCalendarFormats: const {CalendarFormat.month: 'Month'},
            headerVisible: false,
            daysOfWeekHeight: 20,
            rowHeight: 32,
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: ZenithTextStyles.bodySmall
                  .copyWith(color: theme.textSecondary),
              weekendStyle:
                  ZenithTextStyles.bodySmall.copyWith(color: theme.tertiary),
              dowTextFormatter: (date, locale) =>
                  DateFormat('E').format(date).substring(0, 1).toUpperCase(),
            ),
            calendarStyle: CalendarStyle(
              cellMargin: const EdgeInsets.all(1),
              defaultTextStyle: ZenithTextStyles.bodySmall,
              weekendTextStyle: ZenithTextStyles.bodySmall,
              todayDecoration: BoxDecoration(
                color: theme.primary.withAlpha(60),
                shape: BoxShape.circle,
              ),
              todayTextStyle:
                  ZenithTextStyles.bodySmall.copyWith(color: Colors.white),
              selectedDecoration: BoxDecoration(
                color: theme.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle:
                  ZenithTextStyles.bodySmall.copyWith(color: Colors.white),
              markerDecoration: BoxDecoration(
                color: theme.secondary,
                shape: BoxShape.circle,
              ),
              markersAutoAligned: false,
              markersMaxCount: 3,
              markerSize: 4,
            ),
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, date, events) {
                final has = eventProvider.hasEvents(date);
                if (!has) return const SizedBox.shrink();
                return Positioned(
                  bottom: 2,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatMonthYear(DateTime date) {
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
    return '${months[date.month - 1]} ${date.year}';
  }
}
