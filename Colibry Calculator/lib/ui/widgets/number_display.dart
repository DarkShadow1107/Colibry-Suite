import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class NumberDisplay extends StatelessWidget {
  final String expression;
  final String result;
  final bool hasMemory;

  const NumberDisplay({
    super.key,
    required this.expression,
    required this.result,
    this.hasMemory = false,
  });

  @override
  Widget build(BuildContext context) {
    final displayExpr = expression.isEmpty ? '0' : expression;

    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (hasMemory)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'M',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.accentCyan,
                  fontSize: 10,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Text(
                displayExpr,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textAlign: TextAlign.right,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Text(
                result,
                style: GlassTextStyles.titleLarge.copyWith(
                  fontSize: result.length > 12 ? 24 : 32,
                  color: GlassColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textAlign: TextAlign.right,
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
