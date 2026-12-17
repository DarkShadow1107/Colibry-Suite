import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../models/calendar_event.dart';
import '../../models/event_category.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class DayTimeline extends StatefulWidget {
  final void Function(CalendarEvent)? onEventTap;

  const DayTimeline({super.key, this.onEventTap});

  @override
  State<DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<DayTimeline> {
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

    final selectedDate = calendarProvider.selectedDate;
    final now = DateTime.now();
    final events = eventProvider.getEventsForDate(selectedDate);

    final allDayEvents = events.where((e) => e.isAllDay).toList();
    final timedEvents = events.where((e) => !e.isAllDay).toList();

    return Column(
      children: [
        _buildDayHeader(calendarProvider, selectedDate, theme, now),
        if (allDayEvents.isNotEmpty) ...[
          const SizedBox(height: 6),
          ...allDayEvents.map((e) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _AllDayEventChip(
                    event: e, onTap: () => widget.onEventTap?.call(e)),
              )),
        ],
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
                child: _buildTimeline(timedEvents, selectedDate, now, theme,
                    widget.onEventTap, _scrollController, themeSettings.use24h),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDayHeader(
    CalendarProvider calProv,
    DateTime date,
    ZenithThemeColors theme,
    DateTime now,
  ) {
    final isToday = isSameDay(date, now);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: calProv.goToPreviousDay,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.chevron_left, size: 18, color: theme.secondary),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('EEEE').format(date),
                style: ZenithTextStyles.titleSmall.copyWith(
                  color: isToday ? theme.secondary : Colors.white,
                ),
              ),
              Text(
                DateFormat('MMMM d, yyyy').format(date),
                style: ZenithTextStyles.bodySmall,
              ),
            ],
          ),
          GestureDetector(
            onTap: calProv.goToNextDay,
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
    List<CalendarEvent> events,
    DateTime date,
    DateTime now,
    ZenithThemeColors theme,
    void Function(CalendarEvent)? onEventTap,
    ScrollController scrollController,
    bool use24h,
  ) {
    const hourHeight = 60.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          controller: scrollController,
          child: SizedBox(
            height: 24 * hourHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 50,
                  child: Column(
                    children: List.generate(24, (hour) {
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
                      ...List.generate(24, (hour) {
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
                                  width: 0.5,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      ...events.map((event) {
                        final startHour = event.startDate.hour +
                            event.startDate.minute / 60.0;
                        final endHour =
                            event.endDate.hour + event.endDate.minute / 60.0;
                        final top = startHour * hourHeight;
                        final height = ((endHour - startHour) * hourHeight)
                            .clamp(20.0, double.infinity);

                        return Positioned(
                          top: top,
                          left: 4,
                          right: 4,
                          height: height,
                          child: GestureDetector(
                            onTap: () => onEventTap?.call(event),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: event.displayColor.withAlpha(40),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: event.displayColor.withAlpha(160),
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
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: event.displayColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (height > 30) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      event.formattedTimeRangeFor(
                                        use24Hour: use24h,
                                      ),
                                      style: const TextStyle(
                                        fontFamily: 'Outfit',
                                        fontSize: 10,
                                        color: GlassColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                  if (height > 50 &&
                                      event.location != null &&
                                      event.location!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on_outlined,
                                            size: 10,
                                            color: GlassColors.textMuted),
                                        const SizedBox(width: 2),
                                        Flexible(
                                          child: Text(
                                            event.location!,
                                            style: const TextStyle(
                                              fontFamily: 'Outfit',
                                              fontSize: 10,
                                              color: GlassColors.textMuted,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      if (isSameDay(date, now))
                        _buildNowLine(now, hourHeight, theme),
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

  Widget _buildNowLine(
      DateTime now, double hourHeight, ZenithThemeColors theme) {
    final nowFraction = (now.hour * 60 + now.minute) / (24 * 60);
    final top = nowFraction * 24 * hourHeight;

    return Positioned(
      top: top - 4,
      left: 0,
      right: 0,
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
}

class _AllDayEventChip extends StatelessWidget {
  final CalendarEvent event;
  final VoidCallback? onTap;

  const _AllDayEventChip({required this.event, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: event.displayColor.withAlpha(30),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: event.displayColor.withAlpha(120),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(event.category.icon, size: 14, color: event.displayColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                event.title,
                style: ZenithTextStyles.labelLarge.copyWith(
                  color: event.displayColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
