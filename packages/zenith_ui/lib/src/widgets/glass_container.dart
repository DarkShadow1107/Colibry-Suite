import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// The base glassmorphic surface used across the Zenith Suite (DESIGN_LANGUAGE.md §6.1).
///
/// Wrap any grouped content in this. It applies the spec'd translucent
/// overlay, hairline border, drop shadow, and a real frosted-glass
/// [BackdropFilter].
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry padding;
  final double borderWidth;
  final Color? color;
  final Color? borderColor;
  final bool elevated;
  final double? maxWidth;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.blur = 8,
    this.padding = const EdgeInsets.all(20),
    this.borderWidth = 0.6,
    this.color,
    this.borderColor,
    this.elevated = true,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = zenithThemeOf(context);
    final tokens = theme.colors;
    final highContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    final baseColor = color ?? tokens.glass;
    final child = Padding(padding: padding, child: this.child);
    final surface = Container(
      decoration: BoxDecoration(
        color: highContrast
            ? Color.alphaBlend(baseColor, theme.background)
            : null,
        gradient: highContrast
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(const Color(0x0AFFFFFF), baseColor),
                  baseColor,
                ],
              ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? tokens.border,
          width: borderWidth,
        ),
      ),
      child: child,
    );
    final sigma = highContrast ? 0.0 : blur.clamp(0.0, 12.0);

    return Container(
      constraints: maxWidth == null
          ? null
          : BoxConstraints(maxWidth: maxWidth!),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: tokens.shadow,
                  blurRadius: 24,
                  spreadRadius: -8,
                  offset: Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: sigma == 0
            ? surface
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: surface,
              ),
      ),
    );
  }
}
