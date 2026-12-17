import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class BreadcrumbBar extends StatelessWidget {
  final String path;
  final void Function(String) onSegmentTap;
  final dynamic theme;

  const BreadcrumbBar({
    super.key,
    required this.path,
    required this.onSegmentTap,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final segments = _buildSegments();

    return SizedBox(
      height: 32,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: segments.length,
        itemBuilder: (context, index) {
          final segment = segments[index];
          final isLast = index == segments.length - 1;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (index > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 12,
                    color: GlassColors.textMuted.withValues(alpha: 0.5),
                  ),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onSegmentTap(segment.path),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isLast
                        ? theme.primary.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: isLast
                        ? Border.all(
                            color: theme.primary.withValues(alpha: 0.3),
                          )
                        : null,
                  ),
                  child: Text(
                    segment.label,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: isLast
                          ? theme.secondary
                          : GlassColors.textSecondary,
                      fontWeight: isLast ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<_BreadcrumbSegment> _buildSegments() {
    final segments = <_BreadcrumbSegment>[];
    final parts = path.split('/').where((s) => s.isNotEmpty).toList();

    segments.add(const _BreadcrumbSegment(label: '/', path: '/'));

    String currentPath = '';
    for (var i = 0; i < parts.length; i++) {
      currentPath = '$currentPath/${parts[i]}';
      segments.add(_BreadcrumbSegment(label: parts[i], path: currentPath));
    }

    return segments;
  }
}

class _BreadcrumbSegment {
  final String label;
  final String path;

  const _BreadcrumbSegment({required this.label, required this.path});
}
