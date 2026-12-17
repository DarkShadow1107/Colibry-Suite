import 'package:flutter/material.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final bool selected;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 20,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: selected
            ? GlassColors.glassWhiteSelected
            : GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: selected ? theme.colors.primary : GlassColors.glassBorder,
          width: selected ? 1.2 : 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: GlassColors.glassShadow,
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: padding,
      child: child,
    );
  }
}
