import 'dart:async';
import 'package:flutter/widgets.dart';

class RunningTimer {
  final String id;
  final String label;
  final int totalSeconds;
  int remainingSeconds;
  bool isRunning;
  bool isCompleted;

  RunningTimer({
    required this.id,
    required this.label,
    required this.totalSeconds,
    required this.remainingSeconds,
    this.isRunning = false,
    this.isCompleted = false,
  });

  double get progress {
    if (totalSeconds == 0) return 0;
    return remainingSeconds / totalSeconds;
  }

  String get formattedRemaining {
    final hours = remainingSeconds ~/ 3600;
    final minutes = (remainingSeconds % 3600) ~/ 60;
    final secs = remainingSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

class TimerProvider extends ChangeNotifier with WidgetsBindingObserver {
  TimerProvider({DateTime Function()? now}) : _now = now ?? DateTime.now {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
  }

  final DateTime Function() _now;
  final List<RunningTimer> _timers = [];
  Timer? _ticker;
  // Keep absolute deadlines so time spent in device sleep still counts.
  final Map<String, DateTime> _deadlines = {};
  final Map<String, Duration> _pausedRemaining = {};
  bool _isDisposed = false;
  bool _foreground = true;
  List<RunningTimer> get timers => List.unmodifiable(_timers);

  void addTimer(String label, int totalSeconds) {
    if (totalSeconds <= 0) return;
    final timer = RunningTimer(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_timers.length}',
      label: label,
      totalSeconds: totalSeconds,
      remainingSeconds: totalSeconds,
    );
    _timers.add(timer);
    _notifyListeners();
  }

  void startTimer(String id) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index != -1 && !_timers[index].isCompleted) {
      if (_timers[index].isRunning) return;
      final now = _now();
      _advance(now);
      _timers[index].isRunning = true;
      _deadlines[id] = now.add(_pausedRemaining.remove(id) ??
          Duration(seconds: _timers[index].remainingSeconds));
      _ensureTicker();
      _notifyListeners();
    }
  }

  void pauseTimer(String id) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index != -1) {
      if (!_timers[index].isRunning) return;
      final now = _now();
      _advance(now);
      final deadline = _deadlines.remove(id);
      if (deadline != null) _pausedRemaining[id] = deadline.difference(now);
      _timers[index].isRunning = false;
      _stopTickerIfIdle();
      _notifyListeners();
    }
  }

  void resetTimer(String id) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index != -1) {
      _advance(_now());
      _timers[index].remainingSeconds = _timers[index].totalSeconds;
      _timers[index].isRunning = false;
      _timers[index].isCompleted = false;
      _deadlines.remove(id);
      _pausedRemaining.remove(id);
      _stopTickerIfIdle();
      _notifyListeners();
    }
  }

  void removeTimer(String id) {
    final changed = _advance(_now());
    final countBefore = _timers.length;
    _timers.removeWhere((t) => t.id == id);
    _deadlines.remove(id);
    _pausedRemaining.remove(id);
    _stopTickerIfIdle();
    if (_timers.length != countBefore || changed) {
      _notifyListeners();
    }
  }

  void tick() {
    final changed = _advance(_now());
    _stopTickerIfIdle();
    if (changed) _notifyListeners();
  }

  bool _advance(DateTime now) {
    var changed = false;
    for (final timer in _timers) {
      if (!timer.isRunning) continue;
      final deadline = _deadlines[timer.id];
      if (deadline == null) continue;
      final remaining = (deadline.difference(now).inMicroseconds /
              Duration.microsecondsPerSecond)
          .ceil();
      final seconds = remaining.clamp(0, timer.totalSeconds);
      changed = changed || seconds != timer.remainingSeconds;
      timer.remainingSeconds = seconds;
      if (timer.remainingSeconds == 0) {
        timer.isRunning = false;
        timer.isCompleted = true;
        _deadlines.remove(timer.id);
      }
    }
    return changed;
  }

  void _ensureTicker() {
    if (!_foreground || _deadlines.isEmpty) return;
    _ticker ??=
        Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
  }

  void _stopTickerIfIdle() {
    if (_timers.any((timer) => timer.isRunning)) return;
    _ticker?.cancel();
    _ticker = null;
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      tick();
      _ensureTicker();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }
}
