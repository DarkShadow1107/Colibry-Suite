import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/sky_cycle.dart';
import '../../models/weather_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadiusGeometry? borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;
  final double blurSigma;

  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius,
    this.backgroundColor,
    this.borderColor,
    this.boxShadow,
    this.blurSigma = 10,
  });

  @override
  Widget build(BuildContext context) {
    final weather = context.select<WeatherProvider, WeatherData?>(
      (provider) => provider.currentWeather,
    );
    final nothingTheme = context.select<ThemeSettings, bool>(
      (settings) => settings.colors.isNothing,
    );
    final surface = SkySurfaceStyle.forWeather(weather);
    final resolvedBackground = nothingTheme
        ? Colors.transparent
        : backgroundColor ?? Color(surface.background);
    final resolvedBorder = nothingTheme
        ? Colors.transparent
        : borderColor ?? Color(surface.border);
    final resolvedBlur =
        nothingTheme ? 0.0 : blurSigma.clamp(0.0, 6.0).toDouble();
    final content = Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(20),
      margin: margin,
      decoration: BoxDecoration(
        color: resolvedBackground,
        borderRadius: borderRadius ?? BorderRadius.circular(24),
        border: Border.all(
          color: resolvedBorder,
          width: 1.0,
        ),
        boxShadow: nothingTheme
            ? const []
            : boxShadow ??
                const [
                  BoxShadow(
                    color: GlassColors.glassShadow,
                    blurRadius: 20,
                    spreadRadius: -8,
                    offset: Offset(0, 10),
                  ),
                ],
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(24),
      child: resolvedBlur == 0
          ? content
          : BackdropFilter(
              filter:
                  ImageFilter.blur(sigmaX: resolvedBlur, sigmaY: resolvedBlur),
              child: content,
            ),
    );
  }
}
