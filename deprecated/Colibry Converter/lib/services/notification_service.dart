import 'dart:io';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConversionNotificationService {
  ConversionNotificationService._();

  static const MethodChannel _channel = MethodChannel(
    'zenith/converter/notifications',
  );
  static const _notificationIdsKey = 'converter_notification_ids';
  static const _nextNotificationIdKey = 'converter_next_notification_id';
  static Future<void> _idQueue = Future<void>.value();

  static Future<void> showCompleted({
    required String title,
    required String outputPath,
    String? notificationKey,
  }) async {
    try {
      if (Platform.isAndroid) {
        final permission = await Permission.notification.request();
        if (!permission.isGranted) return;
      }
      final notificationId = await _persistentNotificationId(
        notificationKey ?? outputPath,
      );
      await _channel.invokeMethod<void>('showConversionNotification', {
        'title': title,
        'outputPath': outputPath,
        'notificationId': notificationId,
      });
    } catch (error) {
      debugPrint('ConversionNotificationService.showCompleted failed: $error');
    }
  }

  static Future<int> _persistentNotificationId(String value) {
    final next = _idQueue.then<int>((_) async {
      final prefs = await SharedPreferences.getInstance();
      final key = value.trim().isEmpty ? '<unknown>' : value.trim();
      final ids = <String, int>{};
      final stored = prefs.getString(_notificationIdsKey);
      if (stored != null && stored.isNotEmpty) {
        try {
          final decoded = jsonDecode(stored);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              if (entry.key is String && entry.value is num) {
                final id = (entry.value as num).toInt();
                if (id > 0) ids[entry.key as String] = id;
              }
            }
          }
        } catch (_) {
          // A corrupt notification map can be rebuilt without affecting jobs.
        }
      }
      final existing = ids[key];
      if (existing != null) return existing;

      var nextId = prefs.getInt(_nextNotificationIdKey) ?? 1000;
      if (nextId <= 0 || nextId >= 0x7fffffff) nextId = 1000;
      while (ids.containsValue(nextId)) {
        nextId++;
        if (nextId >= 0x7fffffff) nextId = 1000;
      }
      ids[key] = nextId;
      while (ids.length > 256) {
        ids.remove(ids.keys.first);
      }
      await prefs.setString(_notificationIdsKey, jsonEncode(ids));
      await prefs.setInt(
        _nextNotificationIdKey,
        nextId == 0x7ffffffe ? 1000 : nextId + 1,
      );
      return nextId;
    });
    _idQueue = next.then<void>((value) {}, onError: (error, stackTrace) {});
    return next;
  }

  @visibleForTesting
  static Future<int> notificationIdForTesting(String value) {
    return _persistentNotificationId(value);
  }
}
