class LapTime {
  final int lapNumber;
  final Duration lapTime;
  final Duration cumulativeTime;

  const LapTime({
    required this.lapNumber,
    required this.lapTime,
    required this.cumulativeTime,
  });

  String get formattedLap {
    return _formatDuration(lapTime);
  }

  String get formattedCumulative {
    return _formatDuration(cumulativeTime);
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    final millis = d.inMilliseconds.remainder(1000) ~/ 10;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(2, '0')}';
  }
}
