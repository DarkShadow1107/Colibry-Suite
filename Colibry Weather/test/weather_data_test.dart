import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_weather/models/weather_data.dart';

void main() {
  test('uses apparent temperature for feels-like data', () {
    final weather = WeatherData.fromJson({
      'current': {
        'temperature_2m': 20,
        'apparent_temperature': 17.5,
        'relative_humidity_2m': 60,
        'weather_code': 1,
        'is_day': 1,
      },
    });

    expect(weather.temperature, 20);
    expect(weather.feelsLike, 17.5);
  });
}
