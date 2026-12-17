import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class WeatherAlert {
  final String event;
  final String awarenessType;
  final String awarenessLevel;
  final String description;
  final DateTime start;
  final DateTime end;
  final String? certainty;
  final String? senderName;
  final String? eventCode;
  final String? regionName;
  final String? level;
  final String? urgency;
  final String? severity;
  final String? instruction;
  final String? response;
  final double? latitude;
  final double? longitude;
  final int? areaId;
  final String? type;
  final String? subtype;
  final String? polygon;
  final DateTime? onset;
  final DateTime? expires;

  const WeatherAlert({
    required this.event,
    required this.awarenessType,
    required this.awarenessLevel,
    required this.description,
    required this.start,
    required this.end,
    this.certainty,
    this.senderName,
    this.eventCode,
    this.regionName,
    this.level,
    this.urgency,
    this.severity,
    this.instruction,
    this.response,
    this.latitude,
    this.longitude,
    this.areaId,
    this.type,
    this.subtype,
    this.polygon,
    this.onset,
    this.expires,
  });

  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    return WeatherAlert(
      event: json['event']?.toString() ?? 'Weather Alert',
      awarenessType: json['awareness_type']?.toString() ??
          json['event_code']?.toString() ??
          json['phenomena']?.toString() ??
          'unknown',
      awarenessLevel: json['awareness_level']?.toString() ??
          json['level']?.toString() ??
          json['significance']?.toString() ??
          'green',
      description:
          json['description']?.toString() ?? json['headline']?.toString() ?? '',
      start: DateTime.tryParse(
              json['start']?.toString() ?? json['onset']?.toString() ?? '') ??
          DateTime.now(),
      end: DateTime.tryParse(
              json['end']?.toString() ?? json['expires']?.toString() ?? '') ??
          DateTime.now(),
      certainty: json['certainty']?.toString(),
      senderName: json['sender_name']?.toString() ?? json['sender']?.toString(),
      eventCode: json['event_code']?.toString() ?? json['event']?.toString(),
      regionName:
          json['region_name']?.toString() ?? json['area_desc']?.toString(),
      level: json['level']?.toString(),
      urgency: json['urgency']?.toString(),
      severity: json['severity']?.toString(),
      instruction: json['instruction']?.toString(),
      response: json['response']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ??
          (json['lat'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble() ??
          (json['lon'] as num?)?.toDouble(),
      areaId:
          (json['area_id'] as num?)?.toInt() ?? (json['id'] as num?)?.toInt(),
      type: json['type']?.toString(),
      subtype: json['subtype']?.toString(),
      polygon: json['polygon']?.toString(),
      onset: DateTime.tryParse(json['onset']?.toString() ?? ''),
      expires: DateTime.tryParse(json['expires']?.toString() ?? ''),
    );
  }

  static List<WeatherAlert> fromApiResponse(Map<String, dynamic> data) {
    final list = <WeatherAlert>[];
    final warnings = data['warnings'] as Map<String, dynamic>?;
    if (warnings == null) return list;

    for (final entry in warnings.entries) {
      if (entry.value is List) {
        for (final item in entry.value as List) {
          if (item is Map<String, dynamic>) {
            list.add(WeatherAlert.fromJson(item));
          }
        }
      }
    }
    list.sort((a, b) => _severityIndex(b.awarenessLevel)
        .compareTo(_severityIndex(a.awarenessLevel)));
    return list;
  }

  static int _severityIndex(String level) {
    switch (level.toLowerCase()) {
      case 'red':
        return 4;
      case 'orange':
        return 3;
      case 'yellow':
        return 2;
      case 'green':
        return 1;
      default:
        return 0;
    }
  }

  int get severityIndex => _severityIndex(awarenessLevel);

  bool get isActive =>
      DateTime.now().isAfter(start) && DateTime.now().isBefore(end);

  bool get isUpcoming => DateTime.now().isBefore(start);

  bool get isExpired => DateTime.now().isAfter(end);

  String get statusLabel {
    if (isExpired) return 'EXPIRED';
    if (isUpcoming) return 'UPCOMING';
    return 'ACTIVE';
  }

  String get levelLabel {
    switch (awarenessLevel.toLowerCase()) {
      case 'red':
        return 'SEVERE';
      case 'orange':
        return 'WARNING';
      case 'yellow':
        return 'WATCH';
      case 'green':
        return 'ADVISORY';
      default:
        return awarenessLevel.toUpperCase();
    }
  }

  Color get levelColor {
    switch (awarenessLevel.toLowerCase()) {
      case 'red':
        return const Color(0xFFFF1744);
      case 'orange':
        return const Color(0xFFFF9100);
      case 'yellow':
        return const Color(0xFFFFD740);
      case 'green':
        return const Color(0xFF69F0AE);
      default:
        return const Color(0xFFFF9100);
    }
  }

  IconData get typeIcon {
    switch (awarenessType.toLowerCase()) {
      case 'wind':
      case 'wind_strong':
      case 'storm':
      case 'storm_strong':
        return LucideIcons.wind;
      case 'rain':
      case 'rain_flood':
      case 'flood':
        return LucideIcons.cloudRain;
      case 'thunderstorm':
      case 'thunderstorm_hail':
        return LucideIcons.cloudLightning;
      case 'fog':
        return LucideIcons.cloudFog;
      case 'snow':
      case 'snow_ice':
      case 'ice':
        return LucideIcons.snowflake;
      case 'heat':
      case 'high_temperature':
      case 'extreme_heat':
        return LucideIcons.thermometer;
      case 'cold':
      case 'low_temperature':
      case 'extreme_cold':
        return LucideIcons.thermometerSnowflake;
      case 'uv':
        return LucideIcons.sun;
      case 'coastal':
        return LucideIcons.waves;
      default:
        return LucideIcons.alertTriangle;
    }
  }
}
