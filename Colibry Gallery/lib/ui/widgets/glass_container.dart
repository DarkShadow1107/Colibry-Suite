import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/colors.dart';

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderWidth;
  final Color? color;
  final Color? borderColor;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 26.0,
    this.blur = 8.0,
    this.padding = const EdgeInsets.all(20.0),
    this.margin,
    this.borderWidth = 0.6,
    this.color,
    this.borderColor,
    this.width,
    this.height,
    this.constraints,
  });

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    final sigma = highContrast ? 0.0 : blur.clamp(0.0, 12.0);
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: highContrast
            ? Color.alphaBlend(
                color ?? GlassColors.glassWhite,
                Theme.of(context).scaffoldBackgroundColor,
              )
            : color ?? GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? GlassColors.glassBorder,
          width: borderWidth,
        ),
      ),
      child: child,
    );
    return Container(
      width: width,
      height: height,
      margin: margin,
      constraints: constraints,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [
          BoxShadow(
            color: GlassColors.glassShadow,
            blurRadius: 24,
            spreadRadius: -8,
            offset: Offset(0, 10),
          ),
        ],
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
