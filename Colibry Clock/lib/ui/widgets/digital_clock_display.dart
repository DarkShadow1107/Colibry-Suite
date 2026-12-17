import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class DigitalClockDisplay extends StatelessWidget {
  const DigitalClockDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    final clock = context.watch<ClockProvider>();
    final theme = context.watch<ThemeSettings>();
    final use24h = theme.use24hFormat;
    final now = clock.now;
    final hour = use24h
        ? now.hour
        : (now.hour > 12 ? now.hour - 12 : (now.hour == 0 ? 12 : now.hour));
    final minute = now.minute;
    final second = now.second;
    final isPm = now.hour >= 12;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _buildTimeBlock(hour.toString().padLeft(2, '0'), isActive: true),
            Text(':',
                style: GlassTextStyles.titleLarge
                    .copyWith(color: GlassColors.textSecondary)),
            _buildTimeBlock(minute.toString().padLeft(2, '0'), isActive: true),
            Text(':',
                style: GlassTextStyles.titleLarge
                    .copyWith(color: GlassColors.textSecondary)),
            _buildTimeBlock(second.toString().padLeft(2, '0'), isActive: false),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!use24h)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      isPm ? const Color(0x20FFA500) : const Color(0x2000FFE0),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isPm ? 'PM' : 'AM',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isPm
                        ? GlassColors.accentOrange
                        : GlassColors.accentAqua,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            if (!use24h) const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x10FFFFFF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                clock.timezoneOffset,
                style: const TextStyle(
                    fontSize: 10,
                    color: GlassColors.textMuted,
                    letterSpacing: 0.5),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimeBlock(String text, {required bool isActive}) {
    return Container(
      width: 64,
      height: 80,
      alignment: Alignment.center,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: isActive ? const Color(0x12FFFFFF) : const Color(0x08FFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? const Color(0x25FFFFFF) : const Color(0x10FFFFFF),
          width: 1,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.white : GlassColors.textMuted,
          letterSpacing: 2,
          height: 1,
        ),
      ),
    );
  }
}
