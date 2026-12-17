import 'dart:async';
import 'package:flutter/widgets.dart';

class ClockProvider extends ChangeNotifier with WidgetsBindingObserver {
  DateTime _now = DateTime.now();
  Timer? _ticker;
  bool _isDisposed = false;

  ClockProvider() {
    // The display only needs one update per second. Keeping this timer in
    // the provider also lets every clock view stay current without each tab
    // owning a separate frame-rate ticker.
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) _startTicker();
  }

  void _startTicker() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => update());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;
    if (state == AppLifecycleState.resumed) {
      update();
      _startTicker();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  DateTime get now => _now;
  String get timezoneOffset {
    final offset = _now.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hours = offset.inHours.abs().toString().padLeft(2, '0');
    final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return 'UTC$sign$hours:$minutes';
  }

  void update() {
    if (_isDisposed) return;
    _now = DateTime.now();
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }
}
