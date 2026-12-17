import 'dart:ui';
import 'package:flutter/services.dart';

/// Utilities for taking advantage of high-refresh-rate displays (90/120/144Hz).
///
/// On Android, the system picks a refresh rate based on the app's window
/// flags. We ask for the highest available rate by setting
/// `android.preferredRefreshRate` and the `Display.preferredRefreshRate`
/// whenever the app is active. This is purely a hint; OEM behaviour still
/// rules in power-save mode.
class HighRefreshRate {
  static const _channel = MethodChannel('zenith/refresh_rate');

  /// Requests the system to use the highest available refresh rate for the
  /// main display. Call this from `main()` after `WidgetsFlutterBinding`.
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

  /// Returns the current display refresh rate, in Hz. Falls back to 60.0.
  static double currentRate() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return 60.0;
    final rate = views.first.display.refreshRate;
    if (rate <= 0) return 60.0;
    return rate;
  }

  /// Picks a [Duration] proportional to the current display rate so an
  /// animation feels the same speed visually at 60Hz and 120Hz.
  static Duration proportional(Duration base) {
    return base; // Flutter animations already use elapsed time, not frame count.
  }
}
