import 'dart:async';

import 'package:flutter/foundation.dart';

/// Counts down a user-requested duration and fires [onExpire] when the
/// remaining time hits zero. Used for the "Sleep timer" feature.
class SleepTimerService extends ChangeNotifier {
  SleepTimerService();

  Timer? _ticker;
  Duration _remaining = Duration.zero;
  DateTime? _endsAt;

  Duration get remaining => _remaining;
  bool get isActive => _ticker != null;
  DateTime? get endsAt => _endsAt;

  void start(Duration duration, {required void Function() onExpire}) {
    cancel();
    if (duration <= Duration.zero) return;
    _remaining = duration;
    _endsAt = DateTime.now().add(duration);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      // Derive from the wall-clock deadline: periodic ticks drift and are
      // delayed while the device dozes, which would otherwise overshoot.
      final endsAt = _endsAt;
      _remaining = endsAt == null
          ? Duration.zero
          : endsAt.difference(DateTime.now());
      if (_remaining <= Duration.zero) {
        _remaining = Duration.zero;
        cancel();
        onExpire();
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void extend(Duration extra) {
    if (_ticker == null) return;
    _remaining += extra;
    _endsAt = _endsAt?.add(extra);
    notifyListeners();
  }

  void cancel() {
    _ticker?.cancel();
    _ticker = null;
    _remaining = Duration.zero;
    _endsAt = null;
    notifyListeners();
  }

  String formatRemaining() {
    final m = _remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = _remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = _remaining.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    cancel();
    super.dispose();
  }
}
