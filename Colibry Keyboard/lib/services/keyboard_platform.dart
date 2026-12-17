import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class KeyboardPlatform {
  KeyboardPlatform._();

  static const _channel = MethodChannel('zenith_keyboard/settings');

  static Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      debugPrint('[KeyboardPlatform] Method not available: $method');
    } on PlatformException catch (error, stackTrace) {
      debugPrint('[KeyboardPlatform] $method failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } catch (error, stackTrace) {
      // Keep optional native integrations from taking down the settings UI.
      debugPrint('[KeyboardPlatform] Unexpected $method failure: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    return null;
  }

  static Future<bool> isKeyboardEnabled() async =>
      await _invoke<bool>('isKeyboardEnabled') ?? false;

  static Future<bool> isDefaultKeyboard() async =>
      await _invoke<bool>('isDefaultKeyboard') ?? false;

  static Future<void> openKeyboardSettings() async {
    await _invoke<void>('openKeyboardSettings');
  }

  static Future<void> openLanguageSettings() async {
    await _invoke<void>('openLanguageSettings');
  }

  static Future<bool> canDrawOverlays() async =>
      await _invoke<bool>('canDrawOverlays') ?? false;

  static Future<bool> openOverlaySettings() async =>
      await _invoke<bool>('openOverlaySettings') ?? false;

  static Future<void> openInputMethodPicker() async {
    await _invoke<void>('openInputMethodPicker');
  }

  static Future<Map<String, dynamic>> getAllPreferences() async {
    final result = await _invoke<Map<Object?, Object?>>('getAllPreferences');
    if (result == null) return const {};
    return Map.unmodifiable({
      for (final entry in result.entries)
        if (entry.key is String) entry.key! as String: entry.value,
    });
  }

  static Future<void> setPreference(String key, Object? value) async {
    await _invoke<void>('setPreference', {'key': key, 'value': value});
  }

  static Future<void> setClipboardSettings({
    required bool enabled,
    required int expiryMinutes,
  }) async {
    await _invoke<void>('setClipboardSettings', {
      'enabled': enabled,
      'expiryMinutes': expiryMinutes,
    });
  }

  static Future<void> setThemeColors(Map<String, String> colors) async {
    await _invoke<void>('setThemeColors', colors);
  }
}
