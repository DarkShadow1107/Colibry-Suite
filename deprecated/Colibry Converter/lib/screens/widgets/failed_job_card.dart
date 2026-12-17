import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';
import '../../models/conversion_job.dart';
import 'glass_card.dart';

class FailedJobCard extends StatefulWidget {
  final ConversionJob job;
  const FailedJobCard({super.key, required this.job});

  @override
  State<FailedJobCard> createState() => _FailedJobCardState();
}

class _FailedJobCardState extends State<FailedJobCard> {
  bool _expanded = false;

  String _tailLines(String text, int lines) {
    if (text.isEmpty) return '';
    final parts = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (parts.isEmpty) return '';
    final start = parts.length > lines ? parts.length - lines : 0;
    return parts.sublist(start).join('\n');
  }

  String _stageLabel(ConversionFailureStage stage) {
    switch (stage) {
      case ConversionFailureStage.download:
        return 'Download';
      case ConversionFailureStage.conversion:
        return 'Conversion';
      case ConversionFailureStage.unknown:
        return 'Failed';
    }
  }

  IconData _stageIcon(ConversionFailureStage stage) {
    switch (stage) {
      case ConversionFailureStage.download:
        return LucideIcons.cloudOff;
      case ConversionFailureStage.conversion:
        return LucideIcons.fileX;
      case ConversionFailureStage.unknown:
        return LucideIcons.alertTriangle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    final job = widget.job;
    final tail = _tailLines(job.errorDetails ?? job.errorMessage ?? '', 8);
    final suggestion = job.errorSuggestion ?? '';
    final hasDetails = (job.errorDetails ?? job.errorMessage ?? '')
        .trim()
        .isNotEmpty;
    final title = job.errorTitle ?? 'Conversion failed';

    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: GlassColors.accentPink.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _stageIcon(job.failureStage),
                  size: 16,
                  color: GlassColors.accentPink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: GlassColors.accentPink,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      job.track.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: GlassColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.5,
                  ),
                ),
                child: Text(
                  _stageLabel(job.failureStage).toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: theme.colors.secondary,
                  ),
                ),
              ),
            ],
          ),
          if (suggestion.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: GlassColors.accentMint.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: GlassColors.accentMint.withValues(alpha: 0.25),
                  width: 0.5,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.lightbulb,
                    size: 12,
                    color: GlassColors.accentMint,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      suggestion,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                        color: GlassColors.textPrimary.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasDetails) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                setState(() => _expanded = !_expanded);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _expanded
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 12,
                          color: GlassColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _expanded
                              ? 'HIDE ERROR DETAILS'
                              : 'SHOW ERROR DETAILS',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: GlassColors.textMuted,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            final txt =
                                job.errorDetails ?? job.errorMessage ?? '';
                            if (txt.isNotEmpty) {
                              Clipboard.setData(ClipboardData(text: txt));
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                const SnackBar(
                                  content: Text('Error copied to clipboard'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                LucideIcons.copy,
                                size: 11,
                                color: GlassColors.textMuted,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'COPY',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: GlassColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _expanded
                          ? (job.errorDetails ?? job.errorMessage ?? '')
                          : tail,
                      style: const TextStyle(
                        fontSize: 10.5,
                        height: 1.4,
                        fontFamily: 'monospace',
                        color: GlassColors.textSecondary,
                      ),
                      maxLines: _expanded ? null : 6,
                      overflow: _expanded
                          ? TextOverflow.visible
                          : TextOverflow.fade,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
