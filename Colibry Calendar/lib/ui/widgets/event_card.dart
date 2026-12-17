import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/calendar_event.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class EventCard extends StatelessWidget {
  final CalendarEvent event;
  final VoidCallback? onTap;
  final bool compact;

  const EventCard({
    super.key,
    required this.event,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: theme.glass,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.border, width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: event.displayColor,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(10),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 8 : 12,
                    vertical: compact ? 6 : 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          if (event.isTask) ...[
                            Icon(
                              event.isCompleted
                                  ? Icons.check_circle
                                  : Icons.flag_outlined,
                              size: compact ? 14 : 16,
                              color: event.displayColor,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Expanded(
                            child: Text(
                              event.title,
                              style: (compact
                                      ? ZenithTextStyles.labelLarge
                                      : ZenithTextStyles.bodyLarge)
                                  .copyWith(
                                decoration: event.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                                color:
                                    event.isCompleted ? theme.textMuted : null,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              event.formattedTimeRangeFor(
                                use24Hour: context.read<ThemeSettings>().use24h,
                              ),
                              style: ZenithTextStyles.bodySmall.copyWith(
                                color: event.displayColor,
                              ),
                            ),
                            if (event.location != null &&
                                event.location!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.location_on_outlined,
                                size: 12,
                                color: GlassColors.textMuted,
                              ),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text(
                                  event.location!,
                                  style: ZenithTextStyles.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
