import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/zenith_track.dart';

class NotificationService {
  NotificationService._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _showing = false;
  static bool _permissionRequested = false;
  static bool _showMetadata = false;
  static bool _lastPlaying = false;
  static ZenithTrack? _lastTrack;
  static Future<void> _operationTail = Future<void>.value();

  static const _channelId = 'playback';
  static const _channelName = 'Playback';
  static const _notificationId = 42;

  static VoidCallback? onPrev;
  static VoidCallback? onPlayPause;
  static VoidCallback? onNext;
  static VoidCallback? onStop;

  static Future<void> init() async {
    if (_initialized) return;
    if (!Platform.isAndroid) {
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidSettings),
      onDidReceiveNotificationResponse: _onResponse,
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'Shows the current track and playback controls.',
          importance: Importance.high,
          playSound: false,
          enableVibration: false,
        ),
      );
    }

    _initialized = true;
  }

  static void configure({required bool showMetadata}) {
    _showMetadata = showMetadata;
    if (_showing) unawaited(updatePlayState(_lastPlaying));
  }

  static Future<void> _requestPermissionIfNeeded() async {
    if (_permissionRequested || !Platform.isAndroid) return;
    _permissionRequested = true;
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('NotificationService.requestNotificationsPermission: $error');
    }
  }

  static void _onResponse(NotificationResponse response) {
    switch (response.actionId) {
      case 'prev':
        onPrev?.call();
        break;
      case 'play':
      case 'pause':
        onPlayPause?.call();
        break;
      case 'next':
        onNext?.call();
        break;
      case 'stop':
        onStop?.call();
        break;
    }
  }

  static Future<void> _enqueue(Future<void> Function() operation) {
    final result = _operationTail.then((_) => operation());
    _operationTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('NotificationService operation failed: $error\n$stack');
      },
    );
    return result;
  }

  static Future<void> show(ZenithTrack track, bool isPlaying) {
    return _enqueue(() async {
      if (!_initialized || !Platform.isAndroid) return;
      await _requestPermissionIfNeeded();
      _lastTrack = track;
      _lastPlaying = isPlaying;
      final fileBitmap = _showMetadata ? _largeIcon(track.coverPath) : null;
      final title = _title(track);
      final body = _body(track, isPlaying);
      if (isPlaying) {
        try {
          final androidPlugin = _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          await androidPlugin?.startForegroundService(
            id: _notificationId,
            title: title,
            body: body,
            notificationDetails: _androidDetails(isPlaying, fileBitmap),
            foregroundServiceTypes: {
              AndroidServiceForegroundType.foregroundServiceTypeMediaPlayback,
            },
          );
        } catch (error) {
          // The regular notification remains useful if a device rejects the
          // optional foreground-service promotion.
          debugPrint('NotificationService.startForegroundService: $error');
        }
      }
      try {
        await _plugin.show(
          id: _notificationId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: _androidDetails(isPlaying, fileBitmap),
          ),
        );
        _showing = true;
      } catch (error) {
        debugPrint('NotificationService.show: $error');
      }
    });
  }

  static Future<void> updatePlayState(bool isPlaying) {
    return _enqueue(() async {
      if (!_showing || !Platform.isAndroid) return;
      final track = _lastTrack;
      if (track == null) return;
      _lastPlaying = isPlaying;
      final title = _title(track);
      final body = _body(track, isPlaying);
      try {
        await _plugin.show(
          id: _notificationId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: _androidDetails(
              isPlaying,
              _showMetadata ? _largeIcon(track.coverPath) : null,
            ),
          ),
        );
      } catch (error) {
        debugPrint('NotificationService.updatePlayState: $error');
      }
    });
  }

  static Future<void> dismiss() {
    return _enqueue(() async {
      if (!_showing) return;
      try {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.stopForegroundService();
      } catch (error) {
        debugPrint('NotificationService.stopForegroundService: $error');
      }
      try {
        await _plugin.cancel(id: _notificationId);
      } catch (_) {}
      _showing = false;
      _lastTrack = null;
      _lastPlaying = false;
    });
  }

  static FilePathAndroidBitmap? _largeIcon(String? coverPath) {
    if (coverPath == null || coverPath.isEmpty) return null;
    if (!File(coverPath).existsSync()) return null;
    return FilePathAndroidBitmap(coverPath);
  }

  static String _title(ZenithTrack track) {
    return _showMetadata ? track.displayTitle : 'Player';
  }

  static String _body(ZenithTrack track, bool isPlaying) {
    if (!_showMetadata) return isPlaying ? 'Playing' : 'Paused';
    return isPlaying ? (track.artist ?? track.fileName) : 'Paused';
  }

  static AndroidNotificationDetails _androidDetails(
    bool isPlaying,
    FilePathAndroidBitmap? largeIcon,
  ) {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Now Playing',
      icon: '@mipmap/ic_launcher',
      largeIcon: largeIcon,
      styleInformation: const MediaStyleInformation(),
      category: AndroidNotificationCategory.transport,
      visibility: _showMetadata
          ? NotificationVisibility.public
          : NotificationVisibility.private,
      audioAttributesUsage: AudioAttributesUsage.media,
      showWhen: false,
      ongoing: isPlaying,
      autoCancel: false,
      onlyAlertOnce: true,
      priority: Priority.high,
      actions: _actions(isPlaying),
    );
  }

  static List<AndroidNotificationAction> _actions(bool isPlaying) {
    return [
      const AndroidNotificationAction(
        'prev',
        'Previous',
        showsUserInterface: false,
      ),
      AndroidNotificationAction(
        isPlaying ? 'pause' : 'play',
        isPlaying ? 'Pause' : 'Play',
        showsUserInterface: false,
      ),
      const AndroidNotificationAction(
        'next',
        'Next',
        showsUserInterface: false,
      ),
      const AndroidNotificationAction(
        'stop',
        'Dismiss',
        showsUserInterface: false,
      ),
    ];
  }
}
