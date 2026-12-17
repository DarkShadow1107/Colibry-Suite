import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/world_city.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class WorldCityTile extends StatelessWidget {
  final WorldCity city;
  final VoidCallback? onDelete;
  final bool showDelete;

  const WorldCityTile({
    super.key,
    required this.city,
    this.onDelete,
    this.showDelete = false,
  });

  @override
  Widget build(BuildContext context) {
    final use24h = context.watch<ThemeSettings>().use24hFormat;
    final localTime = city.localNow;

    final hour = use24h
        ? localTime.hour
        : (localTime.hour > 12
            ? localTime.hour - 12
            : (localTime.hour == 0 ? 12 : localTime.hour));
    final minute = localTime.minute;
    final isPm = localTime.hour >= 12;

    final localOffset = DateTime.now().timeZoneOffset.inMinutes;
    final diff = city.liveOffsetMinutes - localOffset;
    final diffText = diff == 0 ? 'Same as local' : _formatDifference(diff);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassColors.glassBorder, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: city.isDaytime
                  ? GlassColors.accentOrange
                  : GlassColors.accentPurple,
              boxShadow: [
                BoxShadow(
                  color: (city.isDaytime
                          ? GlassColors.accentOrange
                          : GlassColors.accentPurple)
                      .withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(city.name,
                    style: GlassTextStyles.bodyMedium
                        .copyWith(color: GlassColors.textPrimary)),
                const SizedBox(height: 2),
                Text(
                  '${city.country} · $diffText',
                  style: GlassTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: GlassColors.textPrimary,
                  letterSpacing: 1,
                ),
              ),
              if (!use24h)
                Text(
                  isPm ? 'PM' : 'AM',
                  style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                ),
            ],
          ),
          if (showDelete) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onDelete,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: GlassColors.accentPink.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text('x',
                      style: TextStyle(
                          color: GlassColors.accentPink,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDifference(int minutes) {
    final sign = minutes < 0 ? '-' : '+';
    final absolute = minutes.abs();
    final hours = absolute ~/ 60;
    final remainder = absolute % 60;
    if (hours == 0) return '$sign${remainder}m';
    if (remainder == 0) return '$sign${hours}h';
    return '$sign${hours}h ${remainder}m';
  }
}
