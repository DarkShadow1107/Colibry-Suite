import 'package:flutter/material.dart';
import '../../models/alarm_model.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class AlarmTile extends StatelessWidget {
  final AlarmModel alarm;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const AlarmTile({
    super.key,
    required this.alarm,
    required this.onToggle,
    required this.onDelete,
    required this.onTap,
  });

  String get _repeatText {
    if (alarm.repeatDays.isEmpty) return 'Once';
    if (alarm.repeatDays.length == 7) return 'Every day';
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return alarm.repeatDays
        .where((day) => day >= 1 && day <= 7)
        .map((day) => days[day - 1])
        .join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: alarm.isEnabled
                ? const Color(0x30FFFFFF)
                : GlassColors.glassBorder,
            width: alarm.isEnabled ? 1.2 : 1,
          ),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onToggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 26,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  color: alarm.isEnabled
                      ? const Color(0x4000FFE0)
                      : const Color(0x15FFFFFF),
                  border: Border.all(
                    color: alarm.isEnabled
                        ? const Color(0x6000FFE0)
                        : const Color(0x25FFFFFF),
                    width: 1,
                  ),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 200),
                  alignment: alarm.isEnabled
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: alarm.isEnabled
                          ? GlassColors.accentAqua
                          : GlassColors.textMuted,
                      boxShadow: alarm.isEnabled
                          ? [
                              BoxShadow(
                                  color: GlassColors.accentAqua
                                      .withValues(alpha: 0.4),
                                  blurRadius: 6)
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        alarm.timeString,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: alarm.isEnabled
                              ? GlassColors.textPrimary
                              : GlassColors.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      if (alarm.label.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          '·  ${alarm.label}',
                          style: GlassTextStyles.bodySmall.copyWith(
                            color: alarm.isEnabled
                                ? GlassColors.textSecondary
                                : GlassColors.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _repeatText,
                    style: GlassTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: onDelete,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: GlassColors.accentPink.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text(
                    'x',
                    style: TextStyle(
                        color: GlassColors.accentPink,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
