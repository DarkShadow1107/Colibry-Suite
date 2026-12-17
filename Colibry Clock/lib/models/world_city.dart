import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class WorldCity {
  static bool _timeZonesInitialized = false;

  final String name;
  final String country;
  final String timezoneId;
  final double utcOffsetHours;

  const WorldCity({
    required this.name,
    required this.country,
    required this.timezoneId,
    required this.utcOffsetHours,
  });

  String get id => '$name|$timezoneId';

  /// Current time in this city, computed from its IANA timezone so DST is
  /// handled correctly (the static [utcOffsetHours] can't track DST).
  DateTime get localNow {
    try {
      _initializeTimeZones();
      final loc = tz.getLocation(timezoneId);
      return tz.TZDateTime.now(loc);
    } catch (_) {
      return DateTime.now().toUtc().add(Duration(minutes: utcOffsetMinutes));
    }
  }

  bool get isDaytime {
    final localHour = localNow.hour;
    return localHour >= 6 && localHour < 18;
  }

  /// Live UTC offset in hours (DST-aware), for display labels.
  int get utcOffsetMinutes => (utcOffsetHours * 60).round();

  int get liveOffsetMinutes {
    try {
      _initializeTimeZones();
      final loc = tz.getLocation(timezoneId);
      return tz.TZDateTime.now(loc).timeZoneOffset.inMinutes;
    } catch (_) {
      return utcOffsetMinutes;
    }
  }

  double get liveOffsetHours {
    return liveOffsetMinutes / 60.0;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'country': country,
        'timezoneId': timezoneId,
        // Minutes preserve quarter-hour and half-hour zones exactly.
        'utcOffsetMinutes': utcOffsetMinutes,
      };

  factory WorldCity.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString().trim() ?? '';
    final country = json['country']?.toString().trim() ?? '';
    final timezoneId = json['timezoneId']?.toString().trim() ?? '';
    if (name.isEmpty || timezoneId.isEmpty) {
      throw const FormatException('Invalid saved world-clock city');
    }

    final rawMinutes = json['utcOffsetMinutes'];
    final minutes = rawMinutes is num
        ? rawMinutes.toInt()
        : (((json['utcOffsetHours'] as num?)?.toDouble() ?? 0) * 60).round();
    return WorldCity(
      name: name,
      country: country,
      timezoneId: timezoneId,
      utcOffsetHours: minutes / 60.0,
    );
  }

  static void _initializeTimeZones() {
    if (_timeZonesInitialized) return;
    tz_data.initializeTimeZones();
    _timeZonesInitialized = true;
  }

  static String formatUtcOffset(int minutes) {
    final sign = minutes < 0 ? '-' : '+';
    final absolute = minutes.abs();
    final hours = (absolute ~/ 60).toString().padLeft(2, '0');
    final remainder = (absolute % 60).toString().padLeft(2, '0');
    return 'UTC$sign$hours:$remainder';
  }

  static List<WorldCity> presetCities() {
    return [
      const WorldCity(
          name: 'New York',
          country: 'USA',
          timezoneId: 'America/New_York',
          utcOffsetHours: -4),
      const WorldCity(
          name: 'Los Angeles',
          country: 'USA',
          timezoneId: 'America/Los_Angeles',
          utcOffsetHours: -7),
      const WorldCity(
          name: 'Chicago',
          country: 'USA',
          timezoneId: 'America/Chicago',
          utcOffsetHours: -5),
      const WorldCity(
          name: 'Denver',
          country: 'USA',
          timezoneId: 'America/Denver',
          utcOffsetHours: -6),
      const WorldCity(
          name: 'Phoenix',
          country: 'USA',
          timezoneId: 'America/Phoenix',
          utcOffsetHours: -7),
      const WorldCity(
          name: 'Anchorage',
          country: 'USA',
          timezoneId: 'America/Anchorage',
          utcOffsetHours: -8),
      const WorldCity(
          name: 'Honolulu',
          country: 'USA',
          timezoneId: 'Pacific/Honolulu',
          utcOffsetHours: -10),
      const WorldCity(
          name: 'Toronto',
          country: 'Canada',
          timezoneId: 'America/Toronto',
          utcOffsetHours: -4),
      const WorldCity(
          name: 'Vancouver',
          country: 'Canada',
          timezoneId: 'America/Vancouver',
          utcOffsetHours: -7),
      const WorldCity(
          name: 'Montreal',
          country: 'Canada',
          timezoneId: 'America/Toronto',
          utcOffsetHours: -4),
      const WorldCity(
          name: 'London',
          country: 'UK',
          timezoneId: 'Europe/London',
          utcOffsetHours: 1),
      const WorldCity(
          name: 'Paris',
          country: 'France',
          timezoneId: 'Europe/Paris',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Berlin',
          country: 'Germany',
          timezoneId: 'Europe/Berlin',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Madrid',
          country: 'Spain',
          timezoneId: 'Europe/Madrid',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Rome',
          country: 'Italy',
          timezoneId: 'Europe/Rome',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Amsterdam',
          country: 'Netherlands',
          timezoneId: 'Europe/Amsterdam',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Brussels',
          country: 'Belgium',
          timezoneId: 'Europe/Brussels',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Vienna',
          country: 'Austria',
          timezoneId: 'Europe/Vienna',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Zurich',
          country: 'Switzerland',
          timezoneId: 'Europe/Zurich',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Stockholm',
          country: 'Sweden',
          timezoneId: 'Europe/Stockholm',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Oslo',
          country: 'Norway',
          timezoneId: 'Europe/Oslo',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Copenhagen',
          country: 'Denmark',
          timezoneId: 'Europe/Copenhagen',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Helsinki',
          country: 'Finland',
          timezoneId: 'Europe/Helsinki',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Warsaw',
          country: 'Poland',
          timezoneId: 'Europe/Warsaw',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Prague',
          country: 'Czech Republic',
          timezoneId: 'Europe/Prague',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Budapest',
          country: 'Hungary',
          timezoneId: 'Europe/Budapest',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Athens',
          country: 'Greece',
          timezoneId: 'Europe/Athens',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Istanbul',
          country: 'Turkey',
          timezoneId: 'Europe/Istanbul',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Moscow',
          country: 'Russia',
          timezoneId: 'Europe/Moscow',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Dubai',
          country: 'UAE',
          timezoneId: 'Asia/Dubai',
          utcOffsetHours: 4),
      const WorldCity(
          name: 'Mumbai',
          country: 'India',
          timezoneId: 'Asia/Kolkata',
          utcOffsetHours: 5.5),
      const WorldCity(
          name: 'Delhi',
          country: 'India',
          timezoneId: 'Asia/Kolkata',
          utcOffsetHours: 5.5),
      const WorldCity(
          name: 'Singapore',
          country: 'Singapore',
          timezoneId: 'Asia/Singapore',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Hong Kong',
          country: 'China',
          timezoneId: 'Asia/Hong_Kong',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Shanghai',
          country: 'China',
          timezoneId: 'Asia/Shanghai',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Beijing',
          country: 'China',
          timezoneId: 'Asia/Shanghai',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Tokyo',
          country: 'Japan',
          timezoneId: 'Asia/Tokyo',
          utcOffsetHours: 9),
      const WorldCity(
          name: 'Seoul',
          country: 'South Korea',
          timezoneId: 'Asia/Seoul',
          utcOffsetHours: 9),
      const WorldCity(
          name: 'Bangkok',
          country: 'Thailand',
          timezoneId: 'Asia/Bangkok',
          utcOffsetHours: 7),
      const WorldCity(
          name: 'Jakarta',
          country: 'Indonesia',
          timezoneId: 'Asia/Jakarta',
          utcOffsetHours: 7),
      const WorldCity(
          name: 'Manila',
          country: 'Philippines',
          timezoneId: 'Asia/Manila',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Kuala Lumpur',
          country: 'Malaysia',
          timezoneId: 'Asia/Kuala_Lumpur',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Taipei',
          country: 'Taiwan',
          timezoneId: 'Asia/Taipei',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Sydney',
          country: 'Australia',
          timezoneId: 'Australia/Sydney',
          utcOffsetHours: 10),
      const WorldCity(
          name: 'Melbourne',
          country: 'Australia',
          timezoneId: 'Australia/Melbourne',
          utcOffsetHours: 10),
      const WorldCity(
          name: 'Perth',
          country: 'Australia',
          timezoneId: 'Australia/Perth',
          utcOffsetHours: 8),
      const WorldCity(
          name: 'Auckland',
          country: 'New Zealand',
          timezoneId: 'Pacific/Auckland',
          utcOffsetHours: 12),
      const WorldCity(
          name: 'Rio de Janeiro',
          country: 'Brazil',
          timezoneId: 'America/Sao_Paulo',
          utcOffsetHours: -3),
      const WorldCity(
          name: 'Sao Paulo',
          country: 'Brazil',
          timezoneId: 'America/Sao_Paulo',
          utcOffsetHours: -3),
      const WorldCity(
          name: 'Buenos Aires',
          country: 'Argentina',
          timezoneId: 'America/Argentina/Buenos_Aires',
          utcOffsetHours: -3),
      const WorldCity(
          name: 'Santiago',
          country: 'Chile',
          timezoneId: 'America/Santiago',
          utcOffsetHours: -3),
      const WorldCity(
          name: 'Mexico City',
          country: 'Mexico',
          timezoneId: 'America/Mexico_City',
          utcOffsetHours: -6),
      const WorldCity(
          name: 'Lima',
          country: 'Peru',
          timezoneId: 'America/Lima',
          utcOffsetHours: -5),
      const WorldCity(
          name: 'Bogota',
          country: 'Colombia',
          timezoneId: 'America/Bogota',
          utcOffsetHours: -5),
      const WorldCity(
          name: 'Cairo',
          country: 'Egypt',
          timezoneId: 'Africa/Cairo',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Cape Town',
          country: 'South Africa',
          timezoneId: 'Africa/Johannesburg',
          utcOffsetHours: 2),
      const WorldCity(
          name: 'Lagos',
          country: 'Nigeria',
          timezoneId: 'Africa/Lagos',
          utcOffsetHours: 1),
      const WorldCity(
          name: 'Nairobi',
          country: 'Kenya',
          timezoneId: 'Africa/Nairobi',
          utcOffsetHours: 3),
      const WorldCity(
          name: 'Casablanca',
          country: 'Morocco',
          timezoneId: 'Africa/Casablanca',
          utcOffsetHours: 1),
    ];
  }
}
