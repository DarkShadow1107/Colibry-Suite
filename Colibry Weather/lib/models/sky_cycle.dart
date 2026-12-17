import 'dart:math';

import 'weather_data.dart';

enum SkyPeriod { day, night, dawn, dusk, moonrise, moonset }

class MoonTimes {
  final DateTime? rise;
  final DateTime? set;

  const MoonTimes({this.rise, this.set});
}

class SkyLighting {
  final SkyPeriod period;
  final double warmth;

  const SkyLighting({required this.period, required this.warmth});

  bool get isWarm => warmth > 0;
  bool get isNight =>
      period == SkyPeriod.night ||
      period == SkyPeriod.moonrise ||
      period == SkyPeriod.moonset;

  static SkyLighting forWeather({
    required WeatherData? weather,
    required DateTime? sunrise,
    required DateTime? sunset,
    required MoonTimes moonTimes,
  }) {
    if (weather == null) {
      return const SkyLighting(period: SkyPeriod.night, warmth: 0);
    }

    final now = weather.localTime;
    final clear = weather.weatherCode == 0;
    if (!clear || sunrise == null || sunset == null) {
      return SkyLighting(
        period: weather.isDay ? SkyPeriod.day : SkyPeriod.night,
        warmth: 0,
      );
    }

    final dawnStart = sunrise.subtract(const Duration(minutes: 45));
    final dawnEnd = sunrise.add(const Duration(minutes: 35));
    final duskStart = sunset.subtract(const Duration(minutes: 35));
    final duskEnd = sunset.add(const Duration(minutes: 65));

    if (!now.isBefore(dawnStart) && now.isBefore(dawnEnd)) {
      return SkyLighting(
        period: SkyPeriod.dawn,
        warmth: _ramp(now, dawnStart, dawnEnd),
      );
    }
    if (!now.isBefore(duskStart) && !now.isAfter(duskEnd)) {
      return SkyLighting(
        period: SkyPeriod.dusk,
        warmth: 1.0 - _ramp(now, duskStart, duskEnd),
      );
    }

    if (!now.isBefore(sunset) && _near(now, moonTimes.rise)) {
      return SkyLighting(
        period: SkyPeriod.moonrise,
        warmth: _eventWarmth(now, moonTimes.rise!),
      );
    }
    if (!now.isBefore(moonTimes.set ?? now.add(const Duration(days: 1))) &&
        _near(now, moonTimes.set)) {
      return SkyLighting(
        period: SkyPeriod.moonset,
        warmth: _eventWarmth(now, moonTimes.set!),
      );
    }

    return SkyLighting(
      period: now.isAfter(sunrise) && now.isBefore(sunset)
          ? SkyPeriod.day
          : SkyPeriod.night,
      warmth: 0,
    );
  }

  static double _ramp(DateTime value, DateTime start, DateTime end) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    return ((value.difference(start).inSeconds / total).clamp(0.0, 1.0))
        .toDouble();
  }

  static bool _near(DateTime now, DateTime? event) {
    if (event == null) return false;
    return now.difference(event).abs() <= const Duration(minutes: 55);
  }

  static double _eventWarmth(DateTime now, DateTime event) {
    final minutes = now.difference(event).inMinutes.abs();
    return (1.0 - minutes / 55.0).clamp(0.0, 1.0).toDouble();
  }
}

class SkyEvents {
  // A low-cost lunar position solver. It samples the horizon in 30-minute
  // steps, then interpolates the crossing, which is more than sufficient for
  // a visual transition and avoids another network request.
  static MoonTimes moonTimes({
    required DateTime localDate,
    required int utcOffsetSeconds,
    required double latitude,
    required double longitude,
  }) {
    final localMidnight =
        DateTime.utc(localDate.year, localDate.month, localDate.day);
    final startUtc =
        localMidnight.subtract(Duration(seconds: utcOffsetSeconds + 6 * 3600));
    const step = Duration(minutes: 30);
    const horizon = -0.3;
    DateTime? rise;
    DateTime? set;
    var previousUtc = startUtc;
    var previousAltitude = _moonAltitude(previousUtc, latitude, longitude);

    for (var i = 1; i <= 84; i++) {
      final currentUtc = startUtc.add(step * i);
      final currentAltitude = _moonAltitude(currentUtc, latitude, longitude);
      if (previousAltitude < horizon && currentAltitude >= horizon) {
        rise ??= _crossing(previousUtc, currentUtc, previousAltitude,
                currentAltitude, horizon)
            .add(Duration(seconds: utcOffsetSeconds));
      } else if (previousAltitude >= horizon && currentAltitude < horizon) {
        set ??= _crossing(previousUtc, currentUtc, previousAltitude,
                currentAltitude, horizon)
            .add(Duration(seconds: utcOffsetSeconds));
      }
      previousUtc = currentUtc;
      previousAltitude = currentAltitude;
    }

    bool sameLocalDate(DateTime? value) =>
        value != null &&
        value.year == localDate.year &&
        value.month == localDate.month &&
        value.day == localDate.day;

    return MoonTimes(
      rise: sameLocalDate(rise) ? rise : null,
      set: sameLocalDate(set) ? set : null,
    );
  }

  static DateTime _crossing(
    DateTime start,
    DateTime end,
    double startAltitude,
    double endAltitude,
    double horizon,
  ) {
    final denominator = endAltitude - startAltitude;
    final fraction = denominator.abs() < 0.001
        ? 0.5
        : ((horizon - startAltitude) / denominator).clamp(0.0, 1.0);
    return start.add(Duration(
        milliseconds:
            (end.difference(start).inMilliseconds * fraction).round()));
  }

  static double _moonAltitude(DateTime utc, double latitude, double longitude) {
    const deg = pi / 180.0;
    final days = utc.millisecondsSinceEpoch / 86400000.0 - 10957.5;
    final meanLongitude = (218.316 + 13.176396 * days) * deg;
    final meanAnomaly = (134.963 + 13.064993 * days) * deg;
    final argumentLatitude = (93.272 + 13.229350 * days) * deg;
    final eclipticLongitude = meanLongitude + 6.289 * deg * sin(meanAnomaly);
    final eclipticLatitude = 5.128 * deg * sin(argumentLatitude);
    const obliquity = 23.4397 * deg;
    final rightAscension = atan2(
      sin(eclipticLongitude) * cos(obliquity) -
          tan(eclipticLatitude) * sin(obliquity),
      cos(eclipticLongitude),
    );
    final declination = asin(
      sin(eclipticLatitude) * cos(obliquity) +
          cos(eclipticLatitude) * sin(obliquity) * sin(eclipticLongitude),
    );
    final sidereal = (280.16 + 360.9856235 * days) * deg + longitude * deg;
    final hourAngle = sidereal - rightAscension;
    final latitudeRad = latitude * deg;
    final sineAltitude = sin(latitudeRad) * sin(declination) +
        cos(latitudeRad) * cos(declination) * cos(hourAngle);
    return asin(sineAltitude.clamp(-1.0, 1.0)) / deg;
  }
}

class SkySurfaceStyle {
  final int background;
  final int border;

  const SkySurfaceStyle({required this.background, required this.border});

  static const clearDay =
      SkySurfaceStyle(background: 0x4DFFFFFF, border: 0x80FFFFFF);
  static const grayCloud =
      SkySurfaceStyle(background: 0x4D64717A, border: 0x668B9AA3);
  static const darkNight =
      SkySurfaceStyle(background: 0x4D080C19, border: 0x664D5C78);

  static SkySurfaceStyle forWeather(WeatherData? weather) {
    if (weather == null || !weather.isDay) return darkNight;
    if (weather.weatherCode == 0) return clearDay;
    return grayCloud;
  }
}
