import 'dart:ui';

import 'package:flutter/services.dart';

/// Asks the OS for the highest available refresh rate (90/120/144 Hz).
class HighRefreshRate {
  static const _channel = MethodChannel('zenith/pdf/refresh_rate');

  static Future<void> requestHighRefreshRate() async {
    try {
      await _channel.invokeMethod<void>('requestHighRefreshRate');
    } on PlatformException {
      // No-op on platforms that don't support the channel.
    } on MissingPluginException {
      // No-op.
    } catch (_) {
      // No-op.
    }
  }

  static double currentRate() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return 60.0;
    final rate = views.first.display.refreshRate;
    if (rate <= 0) return 60.0;
    return rate;
  }

  static Duration proportional(Duration base) {
    return base; // Keep visual speed independent of the display refresh rate.
  }
}
