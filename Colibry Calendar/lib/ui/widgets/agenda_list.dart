import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/calendar_event.dart';
import '../theme/text_styles.dart';
import 'event_card.dart';

class AgendaList extends StatelessWidget {
  final void Function(CalendarEvent)? onEventTap;

  const AgendaList({super.key, this.onEventTap});

  @override
  Widget build(BuildContext context) {
    final eventProvider = context.watch<EventProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;
    final upcomingEvents = eventProvider.getUpcomingEvents(days: 60);
    final grouped = _groupByDate(upcomingEvents);

    if (grouped.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_outlined, size: 48, color: theme.textMuted),
            const SizedBox(height: 12),
            Text(
              'No upcoming events',
              style: ZenithTextStyles.bodyLarge.copyWith(
                color: theme.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final entry = grouped.entries.elementAt(index);
        final date = entry.key;
        final events = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: index == 0 ? 0 : 16,
                bottom: 8,
                left: 4,
              ),
              child: Text(
                _formatDateHeader(date),
                style: ZenithTextStyles.sectionLabel(
                  theme.secondary,
                ),
              ),
            ),
            ...events.map((event) => EventCard(
                  event: event,
                  onTap: () => onEventTap?.call(event),
                )),
          ],
        );
      },
    );
  }

  Map<DateTime, List<CalendarEvent>> _groupByDate(List<CalendarEvent> events) {
    final map = <DateTime, List<CalendarEvent>>{};
    for (final event in events) {
      final key = DateTime(
          event.startDate.year, event.startDate.month, event.startDate.day);
      map.putIfAbsent(key, () => []);
      map[key]!.add(event);
    }
    final sortedKeys = map.keys.toList()..sort();
    final sorted = <DateTime, List<CalendarEvent>>{};
    for (final key in sortedKeys) {
      sorted[key] = map[key]!;
    }
    return sorted;
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final check = DateTime(date.year, date.month, date.day);
    final diff = check.difference(today).inDays;

    if (diff == 0) return 'TODAY';
    if (diff == 1) return 'TOMORROW';
    if (diff == -1) return 'YESTERDAY';
    return DateFormat('EEEE, MMMM d').format(date).toUpperCase();
  }
}
