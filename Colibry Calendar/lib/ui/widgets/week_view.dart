import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../models/calendar_event.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class WeekView extends StatefulWidget {
  final void Function(CalendarEvent)? onEventTap;

  const WeekView({super.key, this.onEventTap});

  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(initialScrollOffset: 7 * 60);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calendarProvider = context.watch<CalendarProvider>();
    final eventProvider = context.watch<EventProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    final weekStart = _getWeekStart(calendarProvider.focusedDate);
    final days = List.generate(
        7, (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i));
    final now = DateTime.now();

    return Column(
      children: [
        _buildWeekHeader(calendarProvider, days, theme, now),
        const SizedBox(height: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.glass,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: theme.border, width: 1),
                ),
                child: _buildTimeline(
                  days,
                  eventProvider,
                  theme,
                  now,
                  widget.onEventTap,
                  themeSettings.use24h,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeekHeader(
    CalendarProvider calProv,
    List<DateTime> days,
    ZenithThemeColors theme,
    DateTime now,
  ) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: calProv.goToPreviousWeek,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.chevron_left, size: 18, color: theme.secondary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: days.map((day) {
                final isToday = isSameDay(day, now);
                final isSelected = isSameDay(day, calProv.selectedDate);
                final dayName = DateFormat('EEE').format(day);
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      calProv.setSelectedDate(day);
                      calProv.setFocusedDate(day);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.primary
                            : (isToday
                                ? theme.primary.withAlpha(40)
                                : Colors.transparent),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dayName,
                            style: ZenithTextStyles.bodySmall.copyWith(
                              color: isSelected
                                  ? Colors.white
                                  : GlassColors.textMuted,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : (isToday
                                      ? theme.secondary
                                      : GlassColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: calProv.goToNextWeek,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  Icon(Icons.chevron_right, size: 18, color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(
    List<DateTime> days,
    EventProvider eventProvider,
    ZenithThemeColors theme,
    DateTime now,
    void Function(CalendarEvent)? onEventTap,
    bool use24h,
  ) {
    const hourHeight = 60.0;
    const totalHours = 24;
    return LayoutBuilder(
      builder: (context, constraints) {
        final dayWidth = (constraints.maxWidth - 50) / 7;

        return SingleChildScrollView(
          controller: _scrollController,
          child: SizedBox(
            height: totalHours * hourHeight,
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: Column(
                    children: List.generate(totalHours, (hour) {
                      return SizedBox(
                        height: hourHeight,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${hour.toString().padLeft(2, '0')}:00',
                              style: ZenithTextStyles.bodySmall.copyWith(
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                Container(width: 1, color: theme.border),
                Expanded(
                  child: Stack(
                    children: [
                      ...List.generate(totalHours, (hour) {
                        return Positioned(
                          top: hour * hourHeight,
                          left: 0,
                          right: 0,
                          height: hourHeight,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                    color: theme.border.withAlpha(80),
                                    width: 0.5),
                              ),
                            ),
                          ),
                        );
                      }),
                      ...List.generate(7, (colIndex) {
                        return Positioned(
                          left: colIndex * dayWidth,
                          top: 0,
                          bottom: 0,
                          child: Container(
                            width: 1,
                            color: theme.border.withAlpha(60),
                          ),
                        );
                      }),
                      ..._buildEventBlocks(days, eventProvider, dayWidth,
                          hourHeight, theme, onEventTap, use24h),
                      _buildNowLine(now, days, dayWidth, hourHeight, theme),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildEventBlocks(
    List<DateTime> days,
    EventProvider eventProvider,
    double dayWidth,
    double hourHeight,
    ZenithThemeColors theme,
    void Function(CalendarEvent)? onEventTap,
    bool use24h,
  ) {
    final widgets = <Widget>[];

    for (int dayIndex = 0; dayIndex < days.length; dayIndex++) {
      final day = days[dayIndex];
      final events =
          eventProvider.getEventsForDate(day).where((e) => !e.isAllDay);

      for (final event in events) {
        final startHour = event.startDate.hour + event.startDate.minute / 60.0;
        final endHour = event.endDate.hour + event.endDate.minute / 60.0;
        final top = startHour * hourHeight;
        final height =
            ((endHour - startHour) * hourHeight).clamp(20.0, double.infinity);

        widgets.add(
          Positioned(
            left: dayIndex * dayWidth + 1,
            top: top,
            width: dayWidth - 2,
            height: height,
            child: GestureDetector(
              onTap: () => onEventTap?.call(event),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: event.displayColor.withAlpha(50),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: event.displayColor.withAlpha(180),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      event.title,
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: event.displayColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (height > 28)
                      Text(
                        event.timeDisplayFor(use24Hour: use24h),
                        style: const TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 8,
                          color: GlassColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildNowLine(
    DateTime now,
    List<DateTime> days,
    double dayWidth,
    double hourHeight,
    ZenithThemeColors theme,
  ) {
    final todayIndex = days.indexWhere((d) => isSameDay(d, now));
    if (todayIndex == -1) return const SizedBox.shrink();

    final nowFraction = (now.hour * 60 + now.minute) / (24 * 60);
    final top = nowFraction * 24 * hourHeight;

    return Positioned(
      top: top - 4,
      left: todayIndex * dayWidth,
      width: dayWidth,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.redAccent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: Colors.redAccent.withAlpha(100), blurRadius: 4),
              ],
            ),
          ),
          Expanded(
            child: Container(height: 1.5, color: Colors.redAccent),
          ),
        ],
      ),
    );
  }

  DateTime _getWeekStart(DateTime date) {
    final weekday = date.weekday;
    return DateTime(date.year, date.month, date.day - weekday + 1);
  }
}
