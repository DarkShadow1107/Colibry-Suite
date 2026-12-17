import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/calendar_event.dart';
import '../../models/event_category.dart';
import '../../models/task_priority.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class EventDetailSheet extends StatelessWidget {
  final CalendarEvent event;

  const EventDetailSheet({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final use24h = context.watch<ThemeSettings>().use24h;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: theme.glassSelected,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 4,
                height: 40,
                decoration: BoxDecoration(
                  color: event.displayColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  event.title,
                  style: ZenithTextStyles.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Duplicate',
                onPressed: () {
                  Navigator.pop(context, {'duplicate': true});
                },
                icon: Icon(
                  Icons.copy_outlined,
                  size: 19,
                  color: theme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (event.isTask) ...[
            _DetailRow(
              icon: Icons.checklist_outlined,
              label: 'Type',
              value: event.isCompleted ? 'Completed task' : 'Open task',
              valueColor:
                  event.isCompleted ? theme.textMuted : event.displayColor,
            ),
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.flag_outlined,
              label: 'Priority',
              value: event.taskPriority.displayName,
              valueColor: _priorityColor(event.taskPriority, theme),
            ),
            const SizedBox(height: 12),
          ],
          _DetailRow(
            icon: event.isTask
                ? Icons.flag_outlined
                : (event.isAllDay ? Icons.event_outlined : Icons.access_time),
            label: event.isTask ? 'Due' : 'Time',
            value: event.isAllDay
                ? (event.isTask ? 'Due all day' : 'All day')
                : event.formattedTimeRangeFor(use24Hour: use24h),
          ),
          const SizedBox(height: 12),
          _DetailRow(
            icon: event.reminderMinutes > 0
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
            label: 'Reminder',
            value: _reminderLabel(event.reminderMinutes),
            valueColor:
                event.reminderMinutes > 0 ? theme.secondary : theme.textMuted,
          ),
          if (event.location != null && event.location!.isNotEmpty) ...[
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.location_on_outlined,
              label: 'Location',
              value: event.location!,
            ),
          ],
          const SizedBox(height: 12),
          _DetailRow(
            icon: event.category.icon,
            label: 'Category',
            value: event.category.displayName,
            valueColor: event.displayColor,
          ),
          const SizedBox(height: 12),
          _DetailRow(
            icon: Icons.palette_outlined,
            label: 'Color',
            value: event.customColor == null
                ? 'Category default'
                : 'Custom palette',
            valueColor: event.displayColor,
          ),
          if (event.hasRecurrence) ...[
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.repeat,
              label: 'Repeats',
              value: event.recurrenceRule!.displayText,
            ),
          ],
          if (event.description != null && event.description!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'DESCRIPTION',
              style: ZenithTextStyles.sectionLabel(theme.secondary),
            ),
            const SizedBox(height: 6),
            Text(
              event.description!,
              style: ZenithTextStyles.bodyMedium,
            ),
          ],
          if (event.isTask) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  context.read<EventProvider>().toggleTask(event.id);
                  Navigator.pop(context);
                },
                icon: Icon(
                  event.isCompleted
                      ? Icons.undo_outlined
                      : Icons.check_circle_outline,
                ),
                label: Text(
                  event.isCompleted ? 'Reopen task' : 'Mark complete',
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    side: BorderSide(color: Colors.redAccent.withAlpha(100)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _showDeleteConfirm(context);
                  },
                  child: const Text('Delete',
                      style: TextStyle(color: Colors.redAccent)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context, {'edit': true});
                  },
                  child: Text(event.isTask ? 'Edit Task' : 'Edit Event'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _reminderLabel(int minutes) {
    if (minutes <= 0) return 'Off';
    if (minutes == 1440) return '1 day before';
    return '$minutes minutes before';
  }

  Color _priorityColor(
    TaskPriority priority,
    ZenithThemeColors theme,
  ) {
    switch (priority) {
      case TaskPriority.low:
        return theme.textMuted;
      case TaskPriority.medium:
        return theme.secondary;
      case TaskPriority.high:
        return Colors.orangeAccent;
      case TaskPriority.urgent:
        return Colors.redAccent;
    }
  }

  void _showDeleteConfirm(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            context.read<ThemeSettings>().currentTheme.backgroundCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete Event', style: ZenithTextStyles.titleSmall),
        content: Text(
          'Are you sure you want to delete "${event.title}"?',
          style: ZenithTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<EventProvider>().deleteEvent(event.id);
              Navigator.pop(ctx);
            },
            child:
                const Text('Delete', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon,
            size: 18,
            color: Theme.of(context).colorScheme.onSurface.withAlpha(100)),
        const SizedBox(width: 12),
        Text(label, style: ZenithTextStyles.bodySmall),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: ZenithTextStyles.bodyMedium.copyWith(
              color: valueColor ?? Colors.white,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
