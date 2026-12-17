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
  final bool elevated;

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
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: elevated
            ? const [
                BoxShadow(
                  color: GlassColors.glassShadow,
                  blurRadius: 24,
                  spreadRadius: -8,
                  offset: Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: borderColor ?? GlassColors.glassBorder,
                width: borderWidth,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
