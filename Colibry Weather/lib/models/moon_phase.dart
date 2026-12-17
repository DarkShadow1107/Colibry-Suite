import 'dart:math';

class MoonPhaseInfo {
  final String name;
  final String emoji;
  final double illumination; // 0 to 100 %
  final double ageDays; // 0 to 29.53 days
  final double phaseValue; // 0.0 to 1.0
  final String cameraOrbit; // camera angle for 3D model

  const MoonPhaseInfo({
    required this.name,
    required this.emoji,
    required this.illumination,
    required this.ageDays,
    required this.phaseValue,
    required this.cameraOrbit,
  });

  static MoonPhaseInfo calculate([DateTime? date]) {
    final targetDate = (date ?? DateTime.now()).toUtc();
    // Reference New Moon: January 11, 2024 11:57 UTC
    final refNewMoon = DateTime.utc(2024, 1, 11, 11, 57);

    const double synodicMonth = 29.53058770576;
    final double diffDays = targetDate.difference(refNewMoon).inMilliseconds /
        (1000 * 60 * 60 * 24);

    double age = diffDays % synodicMonth;
    if (age < 0) age += synodicMonth;

    final double phase = age / synodicMonth;
    final double illumination = ((1 - cos(phase * 2 * pi)) / 2) * 100;

    String name;
    String emoji;
    String orbit;

    if (phase < 0.03 || phase >= 0.97) {
      name = 'New Moon';
      emoji = '🌑';
      orbit = '180deg 75deg 105%';
    } else if (phase >= 0.03 && phase < 0.22) {
      name = 'Waxing Crescent';
      emoji = '🌒';
      orbit = '135deg 75deg 105%';
    } else if (phase >= 0.22 && phase < 0.28) {
      name = 'First Quarter';
      emoji = '🌓';
      orbit = '90deg 75deg 105%';
    } else if (phase >= 0.28 && phase < 0.47) {
      name = 'Waxing Gibbous';
      emoji = '🌔';
      orbit = '45deg 75deg 105%';
    } else if (phase >= 0.47 && phase < 0.53) {
      name = 'Full Moon';
      emoji = '🌕';
      orbit = '0deg 75deg 105%';
    } else if (phase >= 0.53 && phase < 0.72) {
      name = 'Waning Gibbous';
      emoji = '🌖';
      orbit = '-45deg 75deg 105%';
    } else if (phase >= 0.72 && phase < 0.78) {
      name = 'Third Quarter';
      emoji = '🌗';
      orbit = '-90deg 75deg 105%';
    } else {
      name = 'Waning Crescent';
      emoji = '🌘';
      orbit = '-135deg 75deg 105%';
    }

    return MoonPhaseInfo(
      name: name,
      emoji: emoji,
      illumination: double.parse(illumination.toStringAsFixed(1)),
      ageDays: double.parse(age.toStringAsFixed(1)),
      phaseValue: phase,
      cameraOrbit: orbit,
    );
  }
}
