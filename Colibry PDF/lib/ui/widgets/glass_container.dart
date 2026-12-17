import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/colors.dart';

/// Frosted glass card — the foundational building block of every
/// Zenith screen. Uses a real [BackdropFilter] for true glassmorphism.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final double blur;
  final bool filled;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.color,
    this.borderColor,
    this.blur = 8,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color:
                  color ??
                  (filled ? GlassColors.glassWhite : Colors.transparent),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: borderColor ?? GlassColors.glassBorder,
                width: 0.6,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
