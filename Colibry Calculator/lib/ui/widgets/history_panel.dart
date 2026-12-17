import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../providers/calculator_provider.dart';
import '../../models/calculation_history.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'package:intl/intl.dart';

class HistoryPanel extends StatelessWidget {
  final List<CalcHistoryEntry> history;
  final ZenithThemeColors theme;
  final void Function(int) onUseResult;
  final VoidCallback onClear;

  const HistoryPanel({
    super.key,
    required this.history,
    required this.theme,
    required this.onUseResult,
    required this.onClear,
  });

  static void show(
    BuildContext context,
    CalculatorProvider provider,
    ZenithThemeColors theme,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _HistorySheet(provider: provider, theme: theme),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _HistorySheet extends StatelessWidget {
  final CalculatorProvider provider;
  final ZenithThemeColors theme;

  const _HistorySheet({required this.provider, required this.theme});

  @override
  Widget build(BuildContext context) {
    final history = provider.history;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.history, size: 18, color: theme.secondary),
                    const SizedBox(width: 8),
                    Text(
                      'HISTORY',
                      style: GlassTextStyles.titleSmall.copyWith(
                        color: theme.secondary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                if (history.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      provider.clearHistory();
                      Navigator.pop(context);
                    },
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 14,
                      color: GlassColors.accentPink,
                    ),
                    label: Text(
                      'CLEAR',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: GlassColors.accentPink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (history.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Column(
                children: [
                  const Icon(
                    LucideIcons.calculator,
                    size: 40,
                    color: GlassColors.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'NO HISTORY YET',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: history.length,
                itemBuilder: (_, i) {
                  final entry = history[i];
                  final timeStr = DateFormat('HH:mm').format(entry.timestamp);

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      provider.useHistoryResult(i);
                      Navigator.pop(context);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: GlassColors.glassBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            entry.expression,
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: GlassColors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                timeStr,
                                style: GlassTextStyles.labelSmall.copyWith(
                                  fontSize: 9,
                                  color: GlassColors.textMuted,
                                ),
                              ),
                              Text(
                                entry.result,
                                style: GlassTextStyles.bodyLarge.copyWith(
                                  color: theme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
