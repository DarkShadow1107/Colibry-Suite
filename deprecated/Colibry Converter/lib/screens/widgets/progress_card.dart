import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';
import '../../models/conversion_job.dart';
import 'glass_card.dart';

class ProgressCard extends StatelessWidget {
  final ConversionJob job;

  const ProgressCard({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    final isCompleted = job.status == ConversionStatus.completed;
    final isFailed = job.status == ConversionStatus.failed;
    final isActive =
        job.status == ConversionStatus.downloading ||
        job.status == ConversionStatus.converting;

    return GlassCard(
      selected: isActive,
      padding: const EdgeInsets.all(16),
      borderRadius: 14,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              job.track.thumbnailUrl,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.music,
                  size: 20,
                  color: theme.colors.secondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.track.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: GlassColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  job.track.author,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                if (isActive)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: job.progress,
                      minHeight: 3,
                      backgroundColor: GlassColors.glassBorder,
                      valueColor: AlwaysStoppedAnimation(
                        isCompleted
                            ? GlassColors.accentMint
                            : theme.colors.primary,
                      ),
                    ),
                  )
                else if (isCompleted)
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.check,
                        size: 14,
                        color: GlassColors.accentMint,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Completed',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: GlassColors.accentMint,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  )
                else if (isFailed)
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.x,
                        size: 14,
                        color: GlassColors.accentPink,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Failed',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: GlassColors.accentPink,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (isActive)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                '${(job.progress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: theme.colors.secondary,
                ),
              ),
            ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, duration: 300.ms);
  }
}
