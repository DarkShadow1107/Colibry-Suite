import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/calendar_event.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'event_card.dart';

class EventSearchSheet extends StatefulWidget {
  final ValueChanged<CalendarEvent>? onEventTap;

  const EventSearchSheet({super.key, this.onEventTap});

  @override
  State<EventSearchSheet> createState() => _EventSearchSheetState();
}

class _EventSearchSheetState extends State<EventSearchSheet> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final eventProvider = context.watch<EventProvider>();
    final results = eventProvider.search(_query);

    return Container(
      constraints: const BoxConstraints(maxHeight: 680),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: theme.glassSelected,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            children: [
              Icon(Icons.search, color: theme.secondary, size: 20),
              const SizedBox(width: 10),
              Text(
                'SEARCH CALENDAR',
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Title, location, description, or person',
              prefixIcon: const Icon(Icons.manage_search_outlined, size: 19),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _controller.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close, size: 18),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _query.trim().isEmpty
                ? _SearchHint(
                    theme: theme, hasEvents: eventProvider.events.isNotEmpty)
                : results.isEmpty
                    ? _SearchHint(
                        theme: theme,
                        title: 'No matches',
                        message: 'Try another word or search location.',
                      )
                    : ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final event = results[index];
                          return EventCard(
                            event: event,
                            onTap: () {
                              Navigator.pop(context);
                              widget.onEventTap?.call(event);
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _SearchHint extends StatelessWidget {
  final ZenithThemeColors theme;
  final bool hasEvents;
  final String? title;
  final String? message;

  const _SearchHint({
    required this.theme,
    this.hasEvents = false,
    this.title,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            title == null
                ? (hasEvents
                    ? Icons.keyboard_alt_outlined
                    : Icons.event_available_outlined)
                : Icons.search_off_outlined,
            size: 42,
            color: theme.primary.withAlpha(150),
          ),
          const SizedBox(height: 12),
          Text(
            title ??
                (hasEvents
                    ? 'Start typing to search'
                    : 'Your calendar is empty'),
            style:
                ZenithTextStyles.bodyLarge.copyWith(color: theme.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            message ??
                (hasEvents
                    ? 'Search across every saved event.'
                    : 'Events you create will appear here.'),
            style: ZenithTextStyles.bodySmall.copyWith(color: theme.textMuted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
