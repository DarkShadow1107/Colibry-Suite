import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/weather_alert.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';

class WeatherWarningSheet extends StatelessWidget {
  final WeatherAlert alert;

  const WeatherWarningSheet({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().colors;
    final color = _alertColor(alert.awarenessLevel);
    final icon = _alertIcon(alert.awarenessType);
    final severityLabel = _alertSeverityLabel(alert.awarenessLevel);

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0x40FFFFFF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withAlpha(30), color.withAlpha(8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withAlpha(40)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: color.withAlpha(35),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, size: 28, color: color),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alert.event.toUpperCase(),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: color,
                              letterSpacing: 0.3,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withAlpha(40),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  severityLabel,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (alert.certainty != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withAlpha(12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    alert.certainty!.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: GlassColors.textSecondary,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.x,
                          size: 18,
                          color: GlassColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    _infoCard('DESCRIPTION', alert.description, color,
                        icon: LucideIcons.info),
                    const SizedBox(height: 12),
                    if (alert.instruction != null &&
                        alert.instruction!.isNotEmpty)
                      _infoCard('INSTRUCTIONS', alert.instruction!, color,
                          icon: LucideIcons.shield, isImportant: true),
                    if (alert.response != null &&
                        alert.response!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _infoCard('RECOMMENDED RESPONSE', alert.response!, color,
                          icon: LucideIcons.alertTriangle),
                    ],
                    const SizedBox(height: 12),
                    _timeCards(color),
                    const SizedBox(height: 16),
                    if (alert.senderName != null ||
                        alert.regionName != null ||
                        alert.eventCode != null)
                      _metaRow(color, alert),
                    if (alert.urgency != null ||
                        alert.severity != null ||
                        alert.certainty != null) ...[
                      const SizedBox(height: 12),
                      _severityRow(color, alert),
                    ],
                    if (alert.latitude != null && alert.longitude != null) ...[
                      const SizedBox(height: 12),
                      _infoCard(
                          'COORDINATES',
                          '${alert.latitude!.toStringAsFixed(4)}, ${alert.longitude!.toStringAsFixed(4)}',
                          color,
                          icon: LucideIcons.mapPin),
                    ],
                    if (alert.polygon != null && alert.polygon!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _infoCard('POLYGON AREA', alert.polygon!, color,
                          icon: LucideIcons.hexagon),
                    ],
                    if (alert.type != null || alert.subtype != null) ...[
                      const SizedBox(height: 12),
                      _infoCard(
                          'TYPE',
                          '${alert.type ?? ''}${alert.subtype != null ? ' — ${alert.subtype}' : ''}',
                          color,
                          icon: LucideIcons.tag),
                    ],
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _infoCard(String title, String value, Color color,
      {IconData? icon, bool isImportant = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: color.withAlpha(200)),
                const SizedBox(width: 5),
              ],
              Text(
                title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color.withAlpha(200),
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isImportant ? color.withAlpha(12) : GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  isImportant ? color.withAlpha(50) : GlassColors.glassBorder,
              width: isImportant ? 1.2 : 1.0,
            ),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: isImportant ? color : GlassColors.textPrimary,
              height: 1.45,
              fontWeight: isImportant ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  Widget _timeCards(Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2),
          child: Row(
            children: [
              Icon(LucideIcons.clock, size: 13, color: color.withAlpha(200)),
              const SizedBox(width: 5),
              Text(
                'VALIDITY PERIOD',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color.withAlpha(200),
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(child: _timeBadge('Start', alert.start, color)),
            const SizedBox(width: 10),
            Expanded(child: _timeBadge('End', alert.end, color)),
          ],
        ),
        if (alert.onset != null || alert.expires != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (alert.onset != null)
                Expanded(child: _timeBadge('Onset', alert.onset!, color)),
              if (alert.onset != null && alert.expires != null)
                const SizedBox(width: 10),
              if (alert.expires != null)
                Expanded(child: _timeBadge('Expires', alert.expires!, color)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _timeBadge(String label, DateTime time, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: color.withAlpha(180),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _formatDate(time),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: GlassColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _formatTime(time),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: GlassColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaRow(Color color, WeatherAlert alert) {
    final items = <Widget>[];
    if (alert.senderName != null) {
      items.add(_metaChip(LucideIcons.building2, alert.senderName!, color));
    }
    if (alert.regionName != null) {
      items.add(_metaChip(LucideIcons.map, alert.regionName!, color));
    }
    if (alert.eventCode != null) {
      items.add(_metaChip(LucideIcons.hash, alert.eventCode!, color));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items,
    );
  }

  Widget _metaChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color.withAlpha(200)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: GlassColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _severityRow(Color color, WeatherAlert alert) {
    final chips = <Widget>[];
    if (alert.urgency != null) {
      chips.add(
          _severityChip('URGENCY', alert.urgency!, _chipColor(alert.urgency!)));
    }
    if (alert.severity != null) {
      chips.add(_severityChip(
          'SEVERITY', alert.severity!, _chipColor(alert.severity!)));
    }
    if (alert.certainty != null) {
      chips.add(_severityChip(
          'CERTAINTY', alert.certainty!, _chipColor(alert.certainty!)));
    }
    return Row(
      children: chips
          .map((c) => Expanded(
                  child: Padding(
                padding: EdgeInsets.only(
                    right: chips.indexOf(c) < chips.length - 1 ? 8 : 0),
                child: c,
              )))
          .toList(),
    );
  }

  Widget _severityChip(String label, String value, Color chipColor) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: chipColor.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w700,
              color: chipColor.withAlpha(200),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: chipColor,
            ),
          ),
        ],
      ),
    );
  }

  Color _chipColor(String value) {
    final v = value.toLowerCase();
    if (v == 'immediate' || v == 'extreme' || v == 'observed')
      return const Color(0xFFFF1744);
    if (v == 'expected' || v == 'severe' || v == 'likely')
      return const Color(0xFFFF9100);
    if (v == 'future' || v == 'moderate' || v == 'possible')
      return const Color(0xFFFFD740);
    return const Color(0xFF69F0AE);
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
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
