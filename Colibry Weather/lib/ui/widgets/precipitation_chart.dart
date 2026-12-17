import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/forecast_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class PrecipitationChart extends StatelessWidget {
  const PrecipitationChart({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.colors;
    final gt = themeSettings.isDark ? GlassTheme.dark : GlassTheme.light;
    final hourly = provider.hourlyForecast;
    // Forecast timestamps are location-local wall-clock values represented as
    // UTC DateTimes. Compare them with the same location clock, not the device
    // timezone, so travel and saved cities do not shift the chart.
    final now = provider.currentWeather?.localTime ?? DateTime.now().toUtc();

    final upcoming = hourly
        .where((h) => h.time.isAfter(now.subtract(const Duration(hours: 1))))
        .take(24)
        .toList();

    final maxProb =
        upcoming.map((h) => h.precipitationProbability ?? 0).fold<int>(0, max);
    final maxPrecip =
        upcoming.map((h) => h.precipitation ?? 0.0).fold<double>(0.0, max);
    final isDry = upcoming.isNotEmpty && maxProb == 0 && maxPrecip == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PRECIPITATION',
                style: ZenithTextStyles.labelSmall(context).copyWith(
                  color: theme.secondary.withAlpha(220),
                ),
              ),
              Text(
                maxPrecip > 0
                    ? 'Peak ${maxPrecip.toStringAsFixed(1)}mm'
                    : upcoming.isEmpty
                        ? 'Waiting for forecast'
                        : 'No precipitation',
                style: ZenithTextStyles.bodySmall(context).copyWith(
                  fontSize: 10,
                  color: gt.textMuted,
                ),
              ),
            ],
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: SizedBox(
            height: 110,
            child: isDry || upcoming.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          upcoming.isEmpty
                              ? Icons.cloud_off_rounded
                              : Icons.water_drop_outlined,
                          size: 28,
                          color: theme.secondary.withAlpha(190),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          upcoming.isEmpty
                              ? 'Forecast data is not available yet'
                              : 'No precipitation expected',
                          textAlign: TextAlign.center,
                          style: ZenithTextStyles.bodyMedium(context).copyWith(
                            color: gt.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          upcoming.isEmpty
                              ? 'Refresh to populate the next 24 hours'
                              : 'The next 24 hours look dry',
                          textAlign: TextAlign.center,
                          style: ZenithTextStyles.bodySmall(context)
                              .copyWith(color: gt.textMuted),
                        ),
                      ],
                    ),
                  )
                : RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _PrecipitationPainter(
                        forecasts: upcoming,
                        maxProb: maxProb,
                        maxPrecip: maxPrecip,
                        barColor: theme.secondary,
                        textColor: gt.textMuted,
                        gridColor: theme.secondary.withAlpha(35),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _PrecipitationPainter extends CustomPainter {
  final List<HourlyForecast> forecasts;
  final int maxProb;
  final double maxPrecip;
  final Color barColor;
  final Color textColor;
  final Color gridColor;

  _PrecipitationPainter({
    required this.forecasts,
    required this.maxProb,
    required this.maxPrecip,
    required this.barColor,
    required this.textColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (forecasts.isEmpty) return;

    const reservedTop = 14.0;
    const reservedBottom = 18.0;
    final chartHeight = size.height - reservedTop - reservedBottom;
    final barAreaWidth = size.width;
    final barWidth = (barAreaWidth / forecasts.length) * 0.65;
    final spacing = (barAreaWidth / forecasts.length) * 0.35;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    canvas.drawLine(
      Offset(0, reservedTop + chartHeight),
      Offset(size.width, reservedTop + chartHeight),
      gridPaint,
    );

    for (int i = 0; i < forecasts.length; i++) {
      final h = forecasts[i];
      final prob = h.precipitationProbability ?? 0;
      final precip = h.precipitation ?? 0.0;

      final probFraction = prob / 100.0;
      final precipFraction = maxPrecip > 0 ? precip / maxPrecip : 0.0;
      final composite = (probFraction * 0.7) + (precipFraction * 0.3);
      final barHeight = (composite.clamp(0.0, 1.0)) * chartHeight;

      final left = i * (barWidth + spacing) + spacing / 2;
      final rect = Rect.fromLTWH(
        left,
        reservedTop + chartHeight - barHeight,
        barWidth,
        barHeight,
      );

      final isSnow = h.weatherCode >= 71 && h.weatherCode <= 86;
      final color = isSnow ? Colors.white.withAlpha(200) : barColor;

      if (barHeight > 0) {
        final rrect = RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        );
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withAlpha(255),
              color.withAlpha(120),
            ],
          ).createShader(rect);
        canvas.drawRRect(rrect, paint);
      }

      if (i % 4 == 0 || i == forecasts.length - 1) {
        final label = _formatHour(h.time);
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: textColor,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            left + barWidth / 2 - tp.width / 2,
            reservedTop + chartHeight + 4,
          ),
        );
      }
    }
  }

  String _formatHour(DateTime dt) {
    if (dt.hour == 0) return '12a';
    if (dt.hour == 12) return '12p';
    if (dt.hour < 12) return '${dt.hour}a';
    return '${dt.hour - 12}p';
  }

  @override
  bool shouldRepaint(covariant _PrecipitationPainter old) =>
      old.forecasts != forecasts ||
      old.maxProb != maxProb ||
      old.maxPrecip != maxPrecip;
}
