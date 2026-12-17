import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/weather_alert.dart';
import '../../models/weather_data.dart';
import '../../models/weather_warning.dart';
import 'glass_container.dart';
import 'weather_warning_sheet.dart';

class WeatherWarningsBar extends StatelessWidget {
  final WeatherData? weather;
  final List<WeatherAlert> alerts;

  const WeatherWarningsBar({
    super.key,
    this.weather,
    this.alerts = const [],
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];

    for (final alert in alerts) {
      items.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: _AlertTile(alert: alert),
      ));
    }

    if (weather != null) {
      final derived = deriveWarnings(weather!);
      for (final w in derived) {
        items.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _DerivedWarningTile(warning: w),
        ));
      }
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Column(children: items);
  }
}

Color _alertColor(String level) => switch (level.toLowerCase()) {
      'red' => const Color(0xFFFF1744),
      'orange' => const Color(0xFFFF9100),
      'yellow' => const Color(0xFFFFD740),
      'green' => const Color(0xFF69F0AE),
      _ => const Color(0xFFFF9100),
    };

IconData _alertIcon(String type) => switch (type) {
      'wind' || 'wind_strong' => LucideIcons.wind,
      'rain/flood' || 'rain' => LucideIcons.cloudRain,
      'thunderstorms' || 'thunderstorm' => LucideIcons.cloudLightning,
      'fog' => LucideIcons.cloudFog,
      'heat' || 'high_temperature' => LucideIcons.thermometer,
      'cold' ||
      'low_temperature' ||
      'snow/ice' ||
      'snow' ||
      'ice' =>
        LucideIcons.snowflake,
      'uv' => LucideIcons.sun,
      _ => LucideIcons.alertTriangle,
    };

String _alertSeverityLabel(String level) => switch (level.toLowerCase()) {
      'red' => 'SEVERE',
      'orange' => 'WARNING',
      'yellow' => 'WATCH',
      'green' => 'ADVISORY',
      _ => 'INFO',
    };

Color _warningColor(WarningSeverity severity) => switch (severity) {
      WarningSeverity.severe => const Color(0xFFFF1744),
      WarningSeverity.warning => const Color(0xFFFF9100),
      WarningSeverity.watch => const Color(0xFFFFD740),
      WarningSeverity.advisory => const Color(0xFF69F0AE),
    };

class _AlertTile extends StatelessWidget {
  final WeatherAlert alert;

  const _AlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    final color = _alertColor(alert.awarenessLevel);
    final icon = _alertIcon(alert.awarenessType);

    return GestureDetector(
      onTap: () => _showDetailSheet(context, alert),
      child: GlassContainer(
        padding: const EdgeInsets.all(12),
        borderRadius: BorderRadius.circular(14),
        blurSigma: 10,
        borderColor: color.withAlpha(80),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          alert.event,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withAlpha(30),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _alertSeverityLabel(alert.awarenessLevel),
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            color: color,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (alert.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      alert.description,
                      style: const TextStyle(
                          fontSize: 11, color: Colors.white70, height: 1.3),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${_formatTime(alert.start)} - ${_formatTime(alert.end)}',
                        style: TextStyle(
                            fontSize: 10, color: color.withAlpha(180)),
                      ),
                      if (alert.senderName != null) ...[
                        const SizedBox(width: 8),
                        Icon(LucideIcons.user,
                            size: 10, color: color.withAlpha(150)),
                        const SizedBox(width: 2),
                        Text(
                          alert.senderName!,
                          style: TextStyle(
                              fontSize: 10, color: color.withAlpha(180)),
                        ),
                      ],
                    ],
                  ),
                  if (alert.certainty != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Certainty: ${alert.certainty}',
                      style:
                          TextStyle(fontSize: 9, color: color.withAlpha(150)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevronRight,
                size: 16, color: color.withAlpha(150)),
          ],
        ),
      ),
    );
  }

  void _showDetailSheet(BuildContext context, WeatherAlert alert) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WeatherWarningSheet(alert: alert),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _DerivedWarningTile extends StatelessWidget {
  final WeatherWarning warning;

  const _DerivedWarningTile({required this.warning});

  @override
  Widget build(BuildContext context) {
    final color = _warningColor(warning.severity);
    final icon = _alertIcon(warning.iconName);

    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: BorderRadius.circular(14),
      blurSigma: 10,
      borderColor: color.withAlpha(80),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      warning.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withAlpha(30),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        warning.severityLabel,
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: color,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  warning.description,
                  style: const TextStyle(
                      fontSize: 11, color: Colors.white70, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
