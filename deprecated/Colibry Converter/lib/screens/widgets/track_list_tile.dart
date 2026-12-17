import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';
import '../../models/track_info.dart';

class TrackListTile extends StatelessWidget {
  final TrackInfo track;
  final int index;
  final int total;

  const TrackListTile({
    super.key,
    required this.track,
    required this.index,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: GlassColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.network(
              track.thumbnailUrl,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhiteSelected,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  LucideIcons.music,
                  size: 16,
                  color: theme.colors.secondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: GlassColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  track.author,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            track.durationFormatted,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: theme.colors.secondary,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(
      duration: 200.ms,
      delay: Duration(milliseconds: 50 * index),
    );
  }
}
