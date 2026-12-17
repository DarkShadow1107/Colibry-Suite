import 'package:flutter/material.dart';
import '../../models/lap_time.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class LapTimeRow extends StatelessWidget {
  final LapTime lap;
  final bool isBest;
  final bool isWorst;

  const LapTimeRow({
    super.key,
    required this.lap,
    this.isBest = false,
    this.isWorst = false,
  });

  @override
  Widget build(BuildContext context) {
    Color? bgColor;
    if (isBest) bgColor = GlassColors.accentMint.withValues(alpha: 0.08);
    if (isWorst) bgColor = GlassColors.accentPink.withValues(alpha: 0.08);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor ?? GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isBest
              ? GlassColors.accentMint.withValues(alpha: 0.3)
              : isWorst
                  ? GlassColors.accentPink.withValues(alpha: 0.3)
                  : GlassColors.glassBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            alignment: Alignment.centerLeft,
            child: Text(
              '#${lap.lapNumber}',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: isBest
                    ? GlassColors.accentMint
                    : isWorst
                        ? GlassColors.accentPink
                        : GlassColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              lap.formattedLap,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isBest
                    ? GlassColors.accentMint
                    : isWorst
                        ? GlassColors.accentPink
                        : GlassColors.textPrimary,
                letterSpacing: 1,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            lap.formattedCumulative,
            style: GlassTextStyles.bodySmall.copyWith(fontSize: 13),
          ),
        ],
      ),
    );
  }
}
