import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/calendar_event.dart';
import '../../models/task_priority.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class TaskList extends StatelessWidget {
  final ValueChanged<CalendarEvent>? onTaskTap;
  final VoidCallback? onAddTask;

  const TaskList({
    super.key,
    this.onTaskTap,
    this.onAddTask,
  });

  @override
  Widget build(BuildContext context) {
    final eventProvider = context.watch<EventProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;
    final tasks = eventProvider.getTasks();
    final openCount = tasks.where((task) => !task.isCompleted).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
          child: Row(
            children: [
              Icon(Icons.checklist_outlined, color: theme.secondary, size: 20),
              const SizedBox(width: 8),
              Text(
                'TASKS',
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
              const SizedBox(width: 8),
              Text(
                '$openCount OPEN',
                style: ZenithTextStyles.sectionLabel(theme.primary),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Add task',
                onPressed: onAddTask,
                icon: Icon(Icons.add_circle_outline, color: theme.primary),
              ),
            ],
          ),
        ),
        Expanded(
          child: tasks.isEmpty
              ? _EmptyTasks(theme: theme, onAddTask: onAddTask)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: tasks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    return _TaskTile(
                      task: task,
                      use24Hour: themeSettings.use24h,
                      theme: theme,
                      onTap: () => onTaskTap?.call(task),
                      onToggle: () => eventProvider.toggleTask(task.id),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  final ZenithThemeColors theme;
  final VoidCallback? onAddTask;

  const _EmptyTasks({required this.theme, this.onAddTask});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline, size: 50, color: theme.primary),
          const SizedBox(height: 12),
          Text(
            'No tasks yet',
            style: ZenithTextStyles.bodyLarge.copyWith(
              color: theme.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add a task with a due date and priority.',
            style: ZenithTextStyles.bodySmall.copyWith(
              color: theme.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAddTask,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add task'),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  final CalendarEvent task;
  final bool use24Hour;
  final ZenithThemeColors theme;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  const _TaskTile({
    required this.task,
    required this.use24Hour,
    required this.theme,
    required this.onTap,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final priorityColor = _priorityColor(task.taskPriority);
    final due = task.isAllDay
        ? DateFormat('EEE, MMM d').format(task.startDate)
        : '${DateFormat('EEE, MMM d').format(task.startDate)} · ${task.formattedTimeRangeFor(use24Hour: use24Hour)}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          color: theme.glass,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.border),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 52,
              decoration: BoxDecoration(
                color: task.displayColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Checkbox(
              value: task.isCompleted,
              onChanged: (_) => onToggle(),
              activeColor: task.displayColor,
              side: BorderSide(color: task.displayColor.withAlpha(180)),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZenithTextStyles.bodyLarge.copyWith(
                      color: task.isCompleted
                          ? theme.textMuted
                          : theme.textSecondary,
                      decoration:
                          task.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.schedule_outlined,
                          size: 13, color: theme.textMuted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          due,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZenithTextStyles.bodySmall.copyWith(
                            color: theme.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.flag_outlined, size: 17, color: priorityColor),
                const SizedBox(height: 2),
                Text(
                  task.taskPriority.displayName,
                  style: ZenithTextStyles.sectionLabel(priorityColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _priorityColor(TaskPriority priority) {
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
}
