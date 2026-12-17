import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/alarm_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/alarm_scheduler.dart';
import '../../ui/widgets/glass_container.dart';

class AlarmFireSheet extends StatelessWidget {
  final String alarmId;

  const AlarmFireSheet({super.key, required this.alarmId});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final provider = context.watch<AlarmProvider>();
    final alarm = provider.getAlarmById(alarmId);

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      child: SafeArea(
        child: alarm == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.alarm_off_rounded, size: 44, color: theme.primary),
                  const SizedBox(height: 12),
                  const Text(
                    'This alarm is no longer available.',
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 20),
                  _ActionButton(
                    label: 'Close',
                    color: theme.primary,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Icon(Icons.alarm, size: 48, color: theme.primary),
                  const SizedBox(height: 12),
                  Text(
                    alarm.label.isEmpty ? 'Alarm' : alarm.label,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    alarm.timeString,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          label: 'Snooze ${alarm.snoozeDuration}m',
                          color: theme.secondary,
                          onTap: () {
                            unawaited(AlarmScheduler.instance.snooze(
                              alarm.id,
                              alarm.snoozeDuration,
                            ));
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _ActionButton(
                          label: 'Dismiss',
                          color: theme.primary,
                          onTap: () {
                            if (!alarm.isRepeating) {
                              provider.setAlarmEnabled(alarm.id, false);
                            }
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: GlassContainer(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
