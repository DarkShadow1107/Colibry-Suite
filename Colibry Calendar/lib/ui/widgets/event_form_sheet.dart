import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/calendar_event.dart';
import '../../models/event_category.dart';
import '../../models/recurrence_rule.dart';
import '../../models/task_priority.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'category_picker.dart';
import 'event_color_picker.dart';
import 'recurrence_picker.dart';

class EventFormSheet extends StatefulWidget {
  final CalendarEvent? existingEvent;
  final DateTime? initialDate;
  final bool initialIsTask;

  const EventFormSheet({
    super.key,
    this.existingEvent,
    this.initialDate,
    this.initialIsTask = false,
  });

  @override
  State<EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends State<EventFormSheet> {
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();

  late DateTime _startDate;
  late DateTime _endDate;
  late bool _isAllDay;
  late bool _isTask;
  late bool _isCompleted;
  late EventCategory _category;
  late TaskPriority _taskPriority;
  late int _reminderMinutes;
  Color? _customColor;
  RecurrenceRule? _recurrenceRule;

  bool get _isEditing => widget.existingEvent != null;

  @override
  void initState() {
    super.initState();
    if (widget.existingEvent != null) {
      final e = widget.existingEvent!;
      _titleController.text = e.title;
      _locationController.text = e.location ?? '';
      _descriptionController.text = e.description ?? '';
      _startDate = e.startDate;
      _endDate = e.endDate;
      _isAllDay = e.isAllDay;
      _isTask = e.isTask;
      _isCompleted = e.isCompleted;
      _category = e.category;
      _taskPriority = e.taskPriority;
      _reminderMinutes = e.reminderMinutes;
      _customColor = e.customColor;
      _recurrenceRule = e.recurrenceRule;
    } else {
      final initial = widget.initialDate ?? DateTime.now();
      final now = DateTime.now();
      _startDate = DateTime(
        initial.year,
        initial.month,
        initial.day,
        now.hour + 1,
        (now.minute ~/ 15) * 15,
      );
      _endDate = _startDate.add(const Duration(hours: 1));
      _isAllDay = false;
      _isTask = widget.initialIsTask;
      _isCompleted = false;
      _category = EventCategory.other;
      _taskPriority = TaskPriority.medium;
      _reminderMinutes = 15;
      _customColor = null;
      _recurrenceRule = null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.glassSelected,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isEditing
                  ? (_isTask ? 'Edit Task' : 'Edit Event')
                  : (_isTask ? 'New Task' : 'New Event'),
              style: ZenithTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 20),
            _buildTypePicker(theme),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              style: ZenithTextStyles.bodyLarge,
              decoration: InputDecoration(
                hintText: _isTask ? 'Task title' : 'Event title',
                prefixIcon: const Icon(Icons.title, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationController,
              style: ZenithTextStyles.bodyMedium,
              decoration: const InputDecoration(
                hintText: 'Location',
                prefixIcon: Icon(Icons.location_on_outlined, size: 18),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _isTask ? 'Due all-day' : 'All-day',
                style: ZenithTextStyles.bodyMedium,
              ),
              value: _isAllDay,
              onChanged: (v) => setState(() {
                _isAllDay = v;
                if (v) {
                  _startDate = DateTime(
                    _startDate.year,
                    _startDate.month,
                    _startDate.day,
                  );
                  _endDate = DateTime(
                    _endDate.year,
                    _endDate.month,
                    _endDate.day,
                    23,
                    59,
                  );
                } else if (!_endDate.isAfter(_startDate)) {
                  _endDate = _startDate.add(const Duration(hours: 1));
                }
              }),
              activeThumbColor: theme.primary,
              tileColor: Colors.transparent,
            ),
            const SizedBox(height: 8),
            if (_isTask)
              _buildDateTimeRow('Due', _startDate, (d) {
                setState(() {
                  _startDate = d;
                  _endDate =
                      _isAllDay ? DateTime(d.year, d.month, d.day, 23, 59) : d;
                });
              })
            else ...[
              _buildDateTimeRow(
                  'Start',
                  _startDate,
                  (d) => setState(() {
                        _startDate = d;
                        if (_endDate.isBefore(_startDate)) {
                          _endDate = _isAllDay
                              ? DateTime(
                                  _startDate.year,
                                  _startDate.month,
                                  _startDate.day,
                                  23,
                                  59,
                                )
                              : _startDate.add(const Duration(hours: 1));
                        }
                      })),
              const SizedBox(height: 12),
              _buildDateTimeRow(
                  'End',
                  _endDate,
                  (d) => setState(() {
                        if (!d.isBefore(_startDate)) {
                          _endDate = d;
                        }
                      })),
            ],
            const SizedBox(height: 20),
            _buildReminderPicker(theme),
            const SizedBox(height: 16),
            EventColorPicker(
              selectedColor: _customColor,
              onColorSelected: (color) => setState(() => _customColor = color),
            ),
            const SizedBox(height: 16),
            if (_isTask) ...[
              _buildPriorityPicker(theme),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Completed', style: ZenithTextStyles.bodyMedium),
                value: _isCompleted,
                activeThumbColor: theme.secondary,
                onChanged: (value) => setState(() => _isCompleted = value),
              ),
              const SizedBox(height: 4),
            ],
            CategoryPicker(
              selectedCategory: _category,
              onCategorySelected: (c) => setState(() => _category = c),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descriptionController,
              style: ZenithTextStyles.bodyMedium,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: _isTask ? 'Notes' : 'Description',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            RecurrencePicker(
              initialRule: _recurrenceRule,
              eventStart: _startDate,
              onChanged: (r) => setState(() => _recurrenceRule = r),
              onClear: () => setState(() => _recurrenceRule = null),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (_isEditing)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        side:
                            BorderSide(color: Colors.redAccent.withAlpha(120)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(context,
                            {'delete': true, 'id': widget.existingEvent!.id});
                      },
                      child: const Text('Delete',
                          style: TextStyle(color: Colors.redAccent)),
                    ),
                  ),
                if (_isEditing) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _saveEvent,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                    ),
                    child: Text(
                      _isEditing
                          ? (_isTask ? 'Update Task' : 'Update Event')
                          : (_isTask ? 'Create Task' : 'Create Event'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypePicker(ZenithThemeColors theme) {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment<bool>(
          value: false,
          icon: Icon(Icons.event_outlined),
          label: Text('Event'),
        ),
        ButtonSegment<bool>(
          value: true,
          icon: Icon(Icons.check_circle_outline),
          label: Text('Task'),
        ),
      ],
      selected: {_isTask},
      showSelectedIcon: false,
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : theme.textSecondary,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? theme.primary
              : theme.glass,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: theme.border)),
      ),
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        setState(() {
          _isTask = selection.first;
          if (_isTask) {
            _endDate = _isAllDay
                ? DateTime(
                    _startDate.year,
                    _startDate.month,
                    _startDate.day,
                    23,
                    59,
                  )
                : _startDate;
            _isCompleted = false;
          } else if (!_endDate.isAfter(_startDate)) {
            _endDate = _startDate.add(const Duration(hours: 1));
          }
        });
      },
    );
  }

  Widget _buildPriorityPicker(ZenithThemeColors theme) {
    return DropdownButtonFormField<TaskPriority>(
      initialValue: _taskPriority,
      decoration: const InputDecoration(
        labelText: 'Priority',
        prefixIcon: Icon(Icons.flag_outlined, size: 18),
      ),
      dropdownColor: theme.backgroundCard,
      items: TaskPriority.values
          .map(
            (priority) => DropdownMenuItem<TaskPriority>(
              value: priority,
              child: Text(priority.displayName),
            ),
          )
          .toList(),
      onChanged: (priority) {
        if (priority != null) {
          setState(() => _taskPriority = priority);
        }
      },
    );
  }

  Widget _buildDateTimeRow(
      String label, DateTime dateTime, ValueChanged<DateTime> onChanged) {
    final theme = context.read<ThemeSettings>().currentTheme;
    return GestureDetector(
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: dateTime,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (date == null || !mounted) return;
        if (_isAllDay) {
          onChanged(
            label == 'Start'
                ? DateTime(date.year, date.month, date.day)
                : DateTime(date.year, date.month, date.day, 23, 59),
          );
          return;
        }
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(dateTime),
        );
        if (time == null || !mounted) return;
        final newDt =
            DateTime(date.year, date.month, date.day, time.hour, time.minute);
        onChanged(newDt);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.glass,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.border),
        ),
        child: Row(
          children: [
            Icon(
              label == 'Due'
                  ? Icons.flag_outlined
                  : (label == 'Start'
                      ? Icons.play_arrow_outlined
                      : Icons.stop_outlined),
              size: 16,
              color: GlassColors.textSecondary,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: ZenithTextStyles.bodyMedium,
            ),
            const Spacer(),
            Text(
              _isAllDay
                  ? DateFormat('MMM d, yyyy').format(dateTime)
                  : DateFormat(
                      context.read<ThemeSettings>().use24h
                          ? 'MMM d, yyyy  HH:mm'
                          : 'MMM d, yyyy  h:mm a',
                    ).format(dateTime),
              style: ZenithTextStyles.bodyMedium.copyWith(color: Colors.white),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.calendar_today,
                size: 14, color: GlassColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderPicker(ZenithThemeColors theme) {
    const options = <int>[0, 5, 10, 15, 30, 60, 1440];
    final value = options.contains(_reminderMinutes) ? _reminderMinutes : 15;
    return DropdownButtonFormField<int>(
      initialValue: value,
      decoration: const InputDecoration(
        labelText: 'Reminder',
        prefixIcon: Icon(Icons.notifications_none_outlined, size: 18),
      ),
      dropdownColor: theme.backgroundCard,
      items: options
          .map(
            (minutes) => DropdownMenuItem<int>(
              value: minutes,
              child: Text(_reminderLabel(minutes)),
            ),
          )
          .toList(),
      onChanged: (minutes) {
        if (minutes != null) setState(() => _reminderMinutes = minutes);
      },
    );
  }

  String _reminderLabel(int minutes) {
    if (minutes == 0) return 'No reminder';
    if (minutes == 1440) return '1 day before';
    return '$minutes minutes before';
  }

  void _saveEvent() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a title')),
      );
      return;
    }

    if (!_isTask && _endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after start time')),
      );
      return;
    }

    final savedEndDate = _isTask
        ? (_isAllDay
            ? DateTime(
                _startDate.year,
                _startDate.month,
                _startDate.day,
                23,
                59,
              )
            : _startDate)
        : _endDate;
    final event = CalendarEvent(
      id: widget.existingEvent?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      location: _locationController.text.trim().isEmpty
          ? null
          : _locationController.text.trim(),
      startDate: _startDate,
      endDate: savedEndDate,
      isAllDay: _isAllDay,
      isTask: _isTask,
      isCompleted: _isTask && _isCompleted,
      taskPriority: _taskPriority,
      category: _category,
      customColor: _customColor,
      recurrenceRule: _recurrenceRule,
      reminderMinutes: _reminderMinutes,
      createdAt: widget.existingEvent?.createdAt,
    );

    final provider = context.read<EventProvider>();
    if (_isEditing) {
      provider.updateEvent(event);
    } else {
      provider.addEvent(event);
    }

    Navigator.pop(context);
  }
}
