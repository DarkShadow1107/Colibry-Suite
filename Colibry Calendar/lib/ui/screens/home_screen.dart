import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/calendar_view_mode.dart';
import '../../models/calendar_event.dart';
import '../theme/colors.dart';
import '../widgets/animated_gradient_bg.dart';
import '../widgets/month_grid_calendar.dart';
import '../widgets/week_view.dart';
import '../widgets/day_timeline.dart';
import '../widgets/agenda_list.dart';
import '../widgets/task_list.dart';
import '../widgets/event_form_sheet.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/event_search_sheet.dart';
import '../widgets/bottom_nav_calendar.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final events = context.watch<EventProvider>();

    return Scaffold(
      backgroundColor: theme.background,
      body: AnimatedGradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Calendar',
                      style: TextStyle(
                          color: theme.primary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              _buildTopBar(context, theme),
              if (events.lastStorageError != null)
                MaterialBanner(
                  content: Text(events.storageReadFailed
                      ? 'Calendar data could not be read. Editing is paused to protect your saved events.'
                      : 'Calendar changes could not be saved. Keep the app open and try again.'),
                  actions: [
                    TextButton(
                      onPressed:
                          events.retryingStorage ? null : events.retryStorage,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              Expanded(
                child: _buildViewContent(context, theme),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton:
          events.storageReadFailed ? null : _buildFab(context, theme),
      bottomNavigationBar: Consumer<CalendarProvider>(
        builder: (context, calProv, _) => BottomNavCalendar(
          currentMode: calProv.viewMode,
          onModeChanged: (mode) => calProv.setViewMode(mode),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, ZenithThemeColors theme) {
    final calProv = context.watch<CalendarProvider>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _navigateBack(calProv),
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
          GestureDetector(
            onTap: () => calProv.goToToday(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: theme.primary.withAlpha(40),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: theme.primary.withAlpha(100), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.today, size: 14, color: theme.primary),
                  const SizedBox(width: 4),
                  Text(
                    'Today',
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => _showSearch(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.search,
                size: 18,
                color: theme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const SettingsSheet(),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.glass,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.settings_outlined,
                  size: 18, color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewContent(BuildContext context, ZenithThemeColors theme) {
    final calProv = context.watch<CalendarProvider>();

    return AnimatedSwitcher(
      duration: 250.ms,
      child: KeyedSubtree(
        key: ValueKey(calProv.viewMode),
        child: _getCurrentView(calProv, context),
      ),
    );
  }

  Widget _getCurrentView(CalendarProvider calProv, BuildContext context) {
    switch (calProv.viewMode) {
      case CalendarViewMode.month:
        return MonthGridCalendar(
          onEventTap: (e) => _showEventDetail(context, e),
          onAddEvent: () => _showEventForm(context),
        );
      case CalendarViewMode.week:
        return WeekView(onEventTap: (e) => _showEventDetail(context, e));
      case CalendarViewMode.day:
        return DayTimeline(onEventTap: (e) => _showEventDetail(context, e));
      case CalendarViewMode.agenda:
        return AgendaList(onEventTap: (e) => _showEventDetail(context, e));
      case CalendarViewMode.tasks:
        return TaskList(
          onTaskTap: (task) => _showEventDetail(context, task),
          onAddTask: () => _showEventForm(context, initialIsTask: true),
        );
    }
  }

  Widget _buildFab(BuildContext context, ZenithThemeColors theme) {
    final isTaskView =
        context.read<CalendarProvider>().viewMode == CalendarViewMode.tasks;
    return GestureDetector(
      onTap: () => _showEventForm(context, initialIsTask: isTaskView),
      child: Container(
        width: 56,
        height: 56,
        margin: const EdgeInsets.only(bottom: 50),
        decoration: BoxDecoration(
          gradient: theme.gradientPrimaryToSecondary() ??
              LinearGradient(
                colors: [theme.primary, theme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: theme.primary.withAlpha(120),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(
          isTaskView ? Icons.check : Icons.add,
          color: Colors.white,
          size: 28,
        ),
      ),
    );
  }

  void _navigateBack(CalendarProvider calProv) {
    switch (calProv.viewMode) {
      case CalendarViewMode.month:
        calProv.goToPreviousMonth();
        break;
      case CalendarViewMode.week:
        calProv.goToPreviousWeek();
        break;
      case CalendarViewMode.day:
        calProv.goToPreviousDay();
        break;
      case CalendarViewMode.agenda:
        calProv.goToPreviousMonth();
        break;
      case CalendarViewMode.tasks:
        break;
    }
  }

  void _showEventForm(
    BuildContext context, {
    CalendarEvent? eventToEdit,
    bool? initialIsTask,
  }) {
    final calProv = context.read<CalendarProvider>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: EventFormSheet(
          existingEvent: eventToEdit,
          initialDate: calProv.selectedDate,
          initialIsTask: initialIsTask ?? eventToEdit?.isTask ?? false,
        ),
      ),
    ).then((result) {
      if (!context.mounted) return;
      if (result != null && result is Map) {
        if (result['edit'] == true && result['id'] != null) {
          final event = context
              .read<EventProvider>()
              .getEventById(result['id'] as String);
          if (event != null) {
            _showEventForm(context, eventToEdit: event);
          }
        } else if (result['delete'] == true && result['id'] != null) {
          context.read<EventProvider>().deleteEvent(result['id'] as String);
        }
      }
    });
  }

  void _showEventDetail(BuildContext context, CalendarEvent event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EventDetailSheet(event: event),
    ).then((result) {
      if (!context.mounted) return;
      if (result != null && result is Map && result['edit'] == true) {
        final current =
            context.read<EventProvider>().getEventById(event.id) ?? event;
        _showEventForm(context, eventToEdit: current);
      } else if (result != null &&
          result is Map &&
          result['duplicate'] == true) {
        context.read<EventProvider>().duplicateEvent(event.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              event.isTask
                  ? 'Task duplicated for tomorrow'
                  : 'Event duplicated for tomorrow',
            ),
          ),
        );
      }
    });
  }

  void _showSearch(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EventSearchSheet(
        onEventTap: (event) => _showEventDetail(context, event),
      ),
    );
  }
}
