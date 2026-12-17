import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/alarm_model.dart';
import '../../providers/alarm_provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/alarm_tile.dart';
import '../../ui/widgets/time_picker_wheel.dart';

class AlarmScreen extends StatelessWidget {
  const AlarmScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final alarmProvider = context.watch<AlarmProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primary,
                      gradient: theme.gradientPrimaryToSecondary(),
                      boxShadow: [
                        BoxShadow(
                            color: theme.secondary.withValues(alpha: 0.3),
                            blurRadius: 10)
                      ],
                    ),
                    child: const Icon(Icons.alarm_rounded,
                        size: 20, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text('ALARMS',
                      style: GlassTextStyles.titleMedium.copyWith(
                        color: theme.secondary,
                        letterSpacing: 2.0,
                      )),
                ),
                const SizedBox(height: 24),
                if (alarmProvider.alarms.isEmpty)
                  GlassContainer(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.alarm_off_rounded,
                              size: 48, color: GlassColors.textMuted),
                          const SizedBox(height: 12),
                          Text('No alarms set',
                              style: GlassTextStyles.bodyLarge
                                  .copyWith(color: GlassColors.textMuted)),
                          const SizedBox(height: 4),
                          Text('Tap + to add your first alarm',
                              style: GlassTextStyles.bodySmall),
                        ],
                      ),
                    ),
                  )
                else ...[
                  GlassContainer(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: theme.secondary.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.alarm_on_rounded,
                              size: 18, color: theme.secondary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('NEXT ALARM',
                                  style: GlassTextStyles.labelSmall.copyWith(
                                    color: theme.secondary,
                                    fontSize: 9,
                                  )),
                              Text(
                                alarmProvider.nextAlarmText,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: GlassColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${alarmProvider.alarms.where((a) => a.isEnabled).length} enabled',
                          style: GlassTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...alarmProvider.sortedAlarms.map((alarm) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AlarmTile(
                          alarm: alarm,
                          onToggle: () => alarmProvider.toggleAlarm(alarm.id),
                          onDelete: () => alarmProvider.removeAlarm(alarm.id),
                          onTap: () =>
                              _showAlarmEditor(context, alarmProvider, alarm),
                        ),
                      )),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () =>
                        _showAlarmEditor(context, alarmProvider, null),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded,
                            size: 18, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('ADD ALARM', style: GlassTextStyles.labelLarge),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAlarmEditor(
      BuildContext context, AlarmProvider provider, AlarmModel? existing) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AlarmEditorSheet(existing: existing, provider: provider),
    );
  }
}

class _AlarmEditorSheet extends StatefulWidget {
  final AlarmModel? existing;
  final AlarmProvider provider;

  const _AlarmEditorSheet({required this.existing, required this.provider});

  @override
  State<_AlarmEditorSheet> createState() => _AlarmEditorSheetState();
}

class _AlarmEditorSheetState extends State<_AlarmEditorSheet> {
  late int _hour;
  late int _minute;
  late bool _isPm;
  late List<int> _repeatDays;
  late String _label;
  late int _snoozeDuration;

  final _labelController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _hour = widget.existing?.hour ?? 7;
    _minute = widget.existing?.minute ?? 0;
    _isPm = widget.existing?.isPm ?? false;
    _repeatDays = List<int>.from(widget.existing?.repeatDays ?? const []);
    _label = widget.existing?.label ?? '';
    _snoozeDuration = widget.existing?.snoozeDuration ??
        context.read<ThemeSettings>().snoozeDuration;
    _labelController.text = _label;
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existing != null ? 'EDIT ALARM' : 'ADD ALARM',
              style:
                  GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
            ),
            const SizedBox(height: 20),
            TimePickerWheel(
              initialHour: _hour,
              initialMinute: _minute,
              initialIsPm: _isPm,
              onHourChanged: (h) => _hour = h,
              onMinuteChanged: (m) => _minute = m,
              onIsPmChanged: (p) => _isPm = p,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('REPEAT',
                  style: GlassTextStyles.labelSmall
                      .copyWith(color: theme.primary, fontSize: 9)),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(7, (index) {
                final day = index + 1;
                final isSelected = _repeatDays.contains(day);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _repeatDays.remove(day);
                      } else {
                        _repeatDays.add(day);
                        _repeatDays.sort();
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? theme.primary.withValues(alpha: 0.2)
                          : GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? theme.primary.withValues(alpha: 0.5)
                            : GlassColors.glassBorder,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      days[index],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color:
                            isSelected ? theme.primary : GlassColors.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: TextField(
                controller: _labelController,
                onChanged: (v) => _label = v,
                style: GlassTextStyles.bodyMedium
                    .copyWith(color: GlassColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Alarm label (optional)',
                  hintStyle: GlassTextStyles.bodyMedium
                      .copyWith(color: GlassColors.textMuted),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  final alarm = AlarmModel(
                    id: widget.existing?.id ?? AlarmModel.generateId(),
                    hour: _hour,
                    minute: _minute,
                    isEnabled: true,
                    repeatDays: _repeatDays,
                    label: _label,
                    snoozeDuration: _snoozeDuration,
                    isPm: _isPm,
                  );
                  if (widget.existing != null) {
                    widget.provider.updateAlarm(widget.existing!.id, alarm);
                  } else {
                    widget.provider.addAlarm(alarm);
                  }
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  widget.existing != null ? 'SAVE CHANGES' : 'ADD ALARM',
                  style: GlassTextStyles.labelLarge,
                ),
              ),
            ),
            if (widget.existing != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  widget.provider.removeAlarm(widget.existing!.id);
                  Navigator.pop(context);
                },
                child: const Text(
                  'DELETE ALARM',
                  style: TextStyle(
                      color: GlassColors.accentPink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
