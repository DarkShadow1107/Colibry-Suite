import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';
import '../../models/audio_format.dart';
import '../../models/conversion_job.dart';
import 'glass_card.dart';

class ResultCard extends StatelessWidget {
  final ConversionJob job;
  final AudioFormat format;

  const ResultCard({
    super.key,
    required this.job,
    this.format = AudioFormat.aac256,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 14,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              job.track.thumbnailUrl,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  LucideIcons.music,
                  size: 24,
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
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      LucideIcons.check,
                      size: 12,
                      color: GlassColors.accentMint,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      format.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: GlassColors.accentMint,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () {
                  if (job.outputPath != null) {
                    OpenFile.open(job.outputPath!);
                  }
                },
                icon: Icon(
                  LucideIcons.play,
                  size: 18,
                  color: theme.colors.secondary,
                ),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                onPressed: () {
                  if (job.outputPath != null) {
                    Share.shareXFiles([
                      XFile(job.outputPath!),
                    ], text: '${job.track.title} - ${job.track.author}');
                  }
                },
                icon: Icon(
                  LucideIcons.share,
                  size: 18,
                  color: theme.colors.secondary,
                ),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, duration: 300.ms);
  }
}
