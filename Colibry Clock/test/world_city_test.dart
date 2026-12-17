import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_clock/models/world_city.dart';
import 'package:zenith_clock/services/settings_service.dart';

void main() {
  test('world-city persistence keeps minute offsets', () {
    const city = WorldCity(
      name: 'Mumbai',
      country: 'India',
      timezoneId: 'Asia/Kolkata',
      utcOffsetHours: 5.5,
    );

    final restored = WorldCity.fromJson(city.toJson());

    expect(city.utcOffsetMinutes, 330);
    expect(restored.utcOffsetMinutes, 330);
    expect(restored.timezoneId, 'Asia/Kolkata');
    expect(WorldCity.formatUtcOffset(330), 'UTC+05:30');
  });

  test('world-clock settings preserve ordering and IANA IDs', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const first = WorldCity(
      name: 'Mumbai',
      country: 'India',
      timezoneId: 'Asia/Kolkata',
      utcOffsetHours: 5.5,
    );
    const second = WorldCity(
      name: 'London',
      country: 'UK',
      timezoneId: 'Europe/London',
      utcOffsetHours: 1,
    );

    await SettingsService.saveWorldCities([first, second]);
    final restored = await SettingsService.loadWorldCities();

    expect(restored.map((city) => city.id), [first.id, second.id]);
    expect(restored.first.utcOffsetMinutes, 330);
  });

  test('quarter-hour offsets survive persistence', () {
    const city = WorldCity(
      name: 'Kathmandu',
      country: 'Nepal',
      timezoneId: 'Asia/Kathmandu',
      utcOffsetHours: 5.75,
    );

    expect(WorldCity.fromJson(city.toJson()).utcOffsetMinutes, 345);
    expect(WorldCity.formatUtcOffset(345), 'UTC+05:45');
  });
}
