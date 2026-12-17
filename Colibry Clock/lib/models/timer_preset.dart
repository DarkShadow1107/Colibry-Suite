class TimerPreset {
  final String label;
  final int seconds;

  const TimerPreset({
    required this.label,
    required this.seconds,
  });

  String get formattedDuration {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m ${secs.toString().padLeft(2, '0')}s';
    }
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static List<TimerPreset> presets() => const [
        TimerPreset(label: '1 min', seconds: 60),
        TimerPreset(label: '3 min', seconds: 180),
        TimerPreset(label: '5 min', seconds: 300),
        TimerPreset(label: '10 min', seconds: 600),
        TimerPreset(label: '15 min', seconds: 900),
        TimerPreset(label: '30 min', seconds: 1800),
        TimerPreset(label: '60 min', seconds: 3600),
      ];
}
