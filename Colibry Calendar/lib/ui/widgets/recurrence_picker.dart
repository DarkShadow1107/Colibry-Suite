import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../models/recurrence_rule.dart';
import '../../providers/theme_settings.dart';
import '../theme/text_styles.dart';

class RecurrencePicker extends StatefulWidget {
  final RecurrenceRule? initialRule;
  final DateTime? eventStart;
  final ValueChanged<RecurrenceRule?> onChanged;
  final VoidCallback? onClear;

  const RecurrencePicker({
    super.key,
    this.initialRule,
    this.eventStart,
    required this.onChanged,
    this.onClear,
  });

  @override
  State<RecurrencePicker> createState() => _RecurrencePickerState();
}

class _RecurrencePickerState extends State<RecurrencePicker> {
  RecurrenceFrequency? _frequency;
  List<int> _daysOfWeek = [];
  DateTime? _endDate;
  int? _maxOccurrences;

  @override
  void initState() {
    super.initState();
    if (widget.initialRule != null) {
      _frequency = widget.initialRule!.frequency;
      _daysOfWeek = List.from(widget.initialRule!.daysOfWeek ?? []);
      _endDate = widget.initialRule!.endDate;
      _maxOccurrences = widget.initialRule!.maxOccurrences;
    }
  }

  void _emit() {
    if (_frequency == null) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(RecurrenceRule(
      frequency: _frequency!,
      daysOfWeek: _daysOfWeek.isNotEmpty ? _daysOfWeek : null,
      endDate: _endDate,
      maxOccurrences: _maxOccurrences,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'RECURRENCE',
              style: ZenithTextStyles.sectionLabel(theme.secondary),
            ),
            if (_frequency != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _frequency = null;
                    _daysOfWeek = [];
                    _endDate = null;
                    _maxOccurrences = null;
                  });
                  widget.onClear?.call();
                  widget.onChanged(null);
                },
                child: const Text('Clear'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: RecurrenceFrequency.values.map((freq) {
            final isSelected = _frequency == freq;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _frequency = isSelected ? null : freq;
                  if (_frequency == freq &&
                      freq == RecurrenceFrequency.weekly) {
                    _daysOfWeek = [
                      (widget.eventStart ?? DateTime.now()).weekday - 1,
                    ];
                  }
                });
                _emit();
              },
              child: AnimatedContainer(
                duration: 200.ms,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? theme.glassSelected : theme.glass,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? theme.borderFocused : theme.border,
                    width: isSelected ? 1.2 : 0.8,
                  ),
                ),
                child: Text(
                  freq.name[0].toUpperCase() + freq.name.substring(1),
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected ? Colors.white : theme.textSecondary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_frequency == RecurrenceFrequency.weekly ||
            _frequency == RecurrenceFrequency.biweekly) ...[
          const SizedBox(height: 12),
          Text(
            'REPEAT ON',
            style: ZenithTextStyles.sectionLabel(theme.textMuted),
          ),
          const SizedBox(height: 8),
          _DayOfWeekSelector(
            selectedDays: _daysOfWeek,
            onChanged: (days) {
              setState(() => _daysOfWeek = days);
              _emit();
            },
          ),
        ],
        if (_frequency != null) ...[
          const SizedBox(height: 12),
          _EndConditionSelector(
            endDate: _endDate,
            maxOccurrences: _maxOccurrences,
            onEndDateChanged: (d) {
              setState(() {
                _endDate = d;
                _maxOccurrences = null;
              });
              _emit();
            },
            onMaxOccurrencesChanged: (n) {
              setState(() {
                _maxOccurrences = n;
                _endDate = null;
              });
              _emit();
            },
          ),
        ],
      ],
    );
  }
}

class _DayOfWeekSelector extends StatelessWidget {
  final List<int> selectedDays;
  final ValueChanged<List<int>> onChanged;

  const _DayOfWeekSelector({
    required this.selectedDays,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(7, (index) {
        final isSelected = selectedDays.contains(index);
        return GestureDetector(
          onTap: () {
            final newDays = List<int>.from(selectedDays);
            if (isSelected) {
              newDays.remove(index);
            } else {
              newDays.add(index);
            }
            onChanged(newDays);
          },
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isSelected ? theme.secondary.withAlpha(50) : theme.glass,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? theme.secondary : theme.border,
                width: isSelected ? 1.5 : 0.8,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              labels[index],
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                color: isSelected ? theme.secondary : theme.textSecondary,
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _EndConditionSelector extends StatelessWidget {
  final DateTime? endDate;
  final int? maxOccurrences;
  final ValueChanged<DateTime?> onEndDateChanged;
  final ValueChanged<int?> onMaxOccurrencesChanged;

  const _EndConditionSelector({
    this.endDate,
    this.maxOccurrences,
    required this.onEndDateChanged,
    required this.onMaxOccurrencesChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ENDS',
          style: ZenithTextStyles.sectionLabel(theme.textMuted),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate:
                        endDate ?? DateTime.now().add(const Duration(days: 30)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                    builder: (context, child) => Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: Theme.of(context).colorScheme.copyWith(
                              primary: theme.primary,
                              surface: theme.backgroundCard,
                            ),
                      ),
                      child: child!,
                    ),
                  );
                  if (date != null) onEndDateChanged(date);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: endDate != null ? theme.glassSelected : theme.glass,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          endDate != null ? theme.borderFocused : theme.border,
                    ),
                  ),
                  child: Text(
                    endDate != null
                        ? 'Until ${endDate!.day}/${endDate!.month}/${endDate!.year}'
                        : 'On date...',
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      color: endDate != null ? Colors.white : theme.textMuted,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  showDialog<int>(
                    context: context,
                    builder: (ctx) {
                      int count = maxOccurrences ?? 10;
                      return StatefulBuilder(
                        builder: (context, setDialogState) => AlertDialog(
                          backgroundColor: theme.backgroundCard,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          title: Text('Occurrences',
                              style: ZenithTextStyles.titleSmall),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    icon:
                                        const Icon(Icons.remove_circle_outline),
                                    onPressed: () => setDialogState(() {
                                      if (count > 1) count--;
                                    }),
                                    color: theme.textSecondary,
                                  ),
                                  Text(
                                    '$count',
                                    style: ZenithTextStyles.titleMedium,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: () => setDialogState(() {
                                      if (count < 365) count++;
                                    }),
                                    color: theme.textSecondary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, count),
                              child: const Text('Set'),
                            ),
                          ],
                        ),
                      );
                    },
                  ).then((value) {
                    if (value != null) onMaxOccurrencesChanged(value);
                  });
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: maxOccurrences != null
                        ? theme.glassSelected
                        : theme.glass,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: maxOccurrences != null
                          ? theme.borderFocused
                          : theme.border,
                    ),
                  ),
                  child: Text(
                    maxOccurrences != null
                        ? '${maxOccurrences}x occurrences'
                        : 'After N times...',
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      color: maxOccurrences != null
                          ? Colors.white
                          : theme.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
