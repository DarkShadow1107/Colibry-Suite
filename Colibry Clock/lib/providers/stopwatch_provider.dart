import 'dart:async';
import 'package:flutter/widgets.dart';
import '../models/lap_time.dart';

class StopwatchProvider extends ChangeNotifier with WidgetsBindingObserver {
  StopwatchProvider({DateTime Function()? now}) : _now = now ?? DateTime.now {
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  final DateTime Function() _now;
  bool _foreground = true;
  Duration _elapsed = Duration.zero;
  bool _isRunning = false;
  final List<LapTime> _laps = [];
  int _lapCounter = 0;
  Timer? _ticker;
  DateTime? _lastTickAt;
  bool _isDisposed = false;

  Duration get elapsed => _elapsed;
  bool get isRunning => _isRunning;
  List<LapTime> get laps => List.unmodifiable(_laps);
  int get lapCount => _lapCounter;

  LapTime? get bestLap {
    if (_laps.isEmpty) return null;
    return _laps.reduce((a, b) => a.lapTime < b.lapTime ? a : b);
  }

  LapTime? get worstLap {
    if (_laps.isEmpty) return null;
    return _laps.reduce((a, b) => a.lapTime > b.lapTime ? a : b);
  }

  String get formattedElapsed {
    final hours = _elapsed.inHours;
    final minutes = _elapsed.inMinutes.remainder(60);
    final seconds = _elapsed.inSeconds.remainder(60);
    final millis = _elapsed.inMilliseconds.remainder(1000) ~/ 10;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(2, '0')}';
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _lastTickAt = _now();
    _startTicker();
    _notifyListeners();
  }

  void stop() {
    if (!_isRunning) return;
    _advance(_now());
    _isRunning = false;
    _ticker?.cancel();
    _ticker = null;
    _lastTickAt = null;
    _notifyListeners();
  }

  void reset() {
    _isRunning = false;
    _ticker?.cancel();
    _ticker = null;
    _lastTickAt = null;
    _elapsed = Duration.zero;
    _laps.clear();
    _lapCounter = 0;
    _notifyListeners();
  }

  void lap() {
    if (!_isRunning) return;
    _advance(_now());
    _lapCounter++;
    final prevCumulative =
        _laps.isEmpty ? Duration.zero : _laps.last.cumulativeTime;
    final lapDuration = _elapsed - prevCumulative;
    _laps.add(LapTime(
      lapNumber: _lapCounter,
      lapTime: lapDuration,
      cumulativeTime: _elapsed,
    ));
    _notifyListeners();
  }

  void tick([Duration? delta]) {
    if (!_isRunning) return;
    final now = _now();
    final effectiveDelta = delta ?? now.difference(_lastTickAt ?? now);
    if (effectiveDelta.isNegative || effectiveDelta == Duration.zero) return;
    _lastTickAt = now;
    _elapsed += effectiveDelta;
    _notifyListeners();
  }

  void _advance(DateTime now) {
    if (!_isRunning) return;
    final lastTickAt = _lastTickAt;
    if (lastTickAt == null) {
      _lastTickAt = now;
      return;
    }
    final delta = now.difference(lastTickAt);
    if (delta.isNegative || delta == Duration.zero) return;
    _lastTickAt = now;
    _elapsed += delta;
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  void _startTicker() {
    if (_foreground && _isRunning) {
      _ticker ??=
          Timer.periodic(const Duration(milliseconds: 50), (_) => tick());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (foreground) {
      if (_isRunning) {
        _advance(_now());
        _notifyListeners();
        _startTicker();
      }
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
