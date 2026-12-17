import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/moon_phase.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class CurrentWeatherCard extends StatelessWidget {
  const CurrentWeatherCard({super.key});

  @override
  Widget build(BuildContext context) {
    final weather = context.watch<WeatherProvider>().currentWeather;
    final provider = context.watch<WeatherProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.colors;

    if (weather == null) return const SizedBox.shrink();

    final code = weather.weatherCode;
    final isDay = weather.isDay;
    final icon = _weatherIcon(code, isDay);
    final moonPhase = MoonPhaseInfo.calculate();

    return GlassContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Weather Visual & Condition Text
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _AnimatedWeatherIcon(
                icon: icon,
                weatherCode: code,
                size: 48,
                color: theme.secondary,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      weather.weatherDescription,
                      style: ZenithTextStyles.titleMedium(context).copyWith(
                        color: theme.secondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Feels like ${provider.displayFeelsLike.toStringAsFixed(1)}${provider.displayTempUnit}',
                      style: ZenithTextStyles.bodySmall(context),
                    ),
                    if (!isDay) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${moonPhase.emoji} ${moonPhase.name}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.secondary.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Main Big Temperature Display
          Text(
            '${provider.displayTemperature.toStringAsFixed(1)}${provider.displayTempUnit}',
            style: ZenithTextStyles.titleLarge(context).copyWith(
              fontSize: 64,
              fontWeight: FontWeight.w300,
              letterSpacing: -1.0,
            ),
          ).animate().fadeIn(duration: 800.ms).scale(
                begin: const Offset(0.95, 0.95),
                duration: 800.ms,
              ),
          const SizedBox(height: 14),

          // Weather Details Row (Wind, Humidity, Pressure)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _miniInfo(context, LucideIcons.wind,
                  '${provider.displayWindSpeed.toStringAsFixed(1)} ${provider.displayWindUnit}'),
              const SizedBox(width: 18),
              _miniInfo(context, LucideIcons.droplets, '${weather.humidity}%'),
              const SizedBox(width: 18),
              _miniInfo(context, LucideIcons.gauge,
                  '${provider.displayPressure.toStringAsFixed(0)} ${provider.displayPressureUnit}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniInfo(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: GlassColors.textMuted),
        const SizedBox(width: 4),
        Text(text, style: ZenithTextStyles.bodySmall(context)),
      ],
    );
  }

  IconData _weatherIcon(int code, bool isDay) {
    switch (code) {
      case 0:
        return isDay ? LucideIcons.sun : LucideIcons.moon;
      case 1:
      case 2:
        return isDay ? LucideIcons.cloudSun : LucideIcons.cloudMoon;
      case 3:
        return LucideIcons.cloud;
      case 45:
      case 48:
        return LucideIcons.cloudFog;
      case 51:
      case 53:
      case 55:
        return LucideIcons.cloudDrizzle;
      case 61:
      case 63:
      case 65:
      case 80:
      case 81:
      case 82:
        return LucideIcons.cloudRain;
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return LucideIcons.cloudSnow;
      case 95:
      case 96:
      case 99:
        return LucideIcons.cloudLightning;
      default:
        return isDay ? LucideIcons.sun : LucideIcons.moon;
    }
  }
}

class _AnimatedWeatherIcon extends StatefulWidget {
  final IconData icon;
  final int weatherCode;
  final double size;
  final Color color;

  const _AnimatedWeatherIcon({
    required this.icon,
    required this.weatherCode,
    required this.size,
    required this.color,
  });

  @override
  State<_AnimatedWeatherIcon> createState() => _AnimatedWeatherIconState();
}

class _AnimatedWeatherIconState extends State<_AnimatedWeatherIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    final reduce = context.read<ThemeSettings>().reduceMotion;
    if (!reduce) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = context.watch<ThemeSettings>().reduceMotion;
    if (reduce && _controller.isAnimating) {
      _controller.stop();
    } else if (!reduce && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        double offset = 0;
        if (!reduce) {
          offset = (widget.weatherCode == 0)
              ? 0
              : (widget.weatherCode >= 51
                  ? _controller.value * 3
                  : _controller.value * 4);
        }

        return Transform.translate(
          offset: Offset(0, -offset),
          child: Icon(
            widget.icon,
            size: widget.size,
            color: widget.color,
          ),
        );
      },
    );
  }
}
