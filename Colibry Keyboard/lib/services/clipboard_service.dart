import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/clipboard_item.dart';
import 'clipboard_store.dart';
import 'database_service.dart';
import 'keyboard_platform.dart';

typedef ClipboardReader = Future<ClipboardData?> Function();
typedef ClipboardWriter = Future<void> Function(ClipboardData data);
typedef PreferencesLoader = Future<SharedPreferences> Function();
const clipboardExpiryOptions = <int>[0, 5, 15, 60, 240, 1440, 10080];

String clipboardExpiryLabel(int minutes) {
  switch (minutes) {
    case 0:
      return 'Never';
    case 5:
      return '5 minutes';
    case 15:
      return '15 minutes';
    case 60:
      return '1 hour';
    case 240:
      return '4 hours';
    case 1440:
      return '1 day';
    case 10080:
      return '7 days';
    default:
      return '$minutes minutes';
  }
}

class ClipboardService with WidgetsBindingObserver {
  ClipboardService({
    ClipboardStore? store,
    ClipboardReader? reader,
    ClipboardWriter? writer,
    PreferencesLoader? preferencesLoader,
  }) : _store = store ?? DatabaseService(),
       _reader = reader ?? (() => Clipboard.getData(Clipboard.kTextPlain)),
       _writer = writer ?? Clipboard.setData,
       _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const maxStoredItems = 500;
  static const _prefKey = 'zenith_clipboard_enabled';
  static const clipboardExpiryKey = 'zenith_clipboard_expiry_minutes';
  static const defaultExpiryMinutes = 15;
  static const _pollInterval = Duration(seconds: 3);
  static const _expiryPollInterval = Duration(minutes: 1);

  final ClipboardStore _store;
  final ClipboardReader _reader;
  final ClipboardWriter _writer;
  final PreferencesLoader _preferencesLoader;

  String? _lastText;
  Timer? _pollTimer;
  Timer? _expiryTimer;
  Future<void>? _checkInFlight;
  int? _expiryMinutes;
  bool _isWatching = false;
  bool _initialized = false;
  bool _foreground = true;
  int _generation = 0;

  void init() {
    if (_initialized) return;
    WidgetsBinding.instance.addObserver(this);
    _initialized = true;
    _expiryTimer = Timer.periodic(_expiryPollInterval, (_) {
      unawaited(purgeExpired());
    });
  }

  void dispose() {
    if (!_initialized) return;
    WidgetsBinding.instance.removeObserver(this);
    _initialized = false;
    stopWatching();
    _lastText = null;
    _expiryTimer?.cancel();
    _expiryTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _generation++;
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!_foreground) return;
    if (_isWatching) _startPolling();
    unawaited(purgeExpired());
  }

  Future<bool> get isEnabled async {
    try {
      final prefs = await _preferencesLoader();
      return prefs.getBool(_prefKey) ?? false;
    } catch (error, stackTrace) {
      debugPrint('[ClipboardService] Failed to read enabled state: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<int> get expiryMinutes async {
    final cached = _expiryMinutes;
    if (cached != null) return cached;
    try {
      final prefs = await _preferencesLoader();
      final value = prefs.getInt(clipboardExpiryKey) ?? defaultExpiryMinutes;
      _expiryMinutes = value.clamp(0, 10080).toInt();
      return _expiryMinutes!;
    } catch (error, stackTrace) {
      debugPrint('[ClipboardService] Failed to read expiry: $error');
      debugPrintStack(stackTrace: stackTrace);
      _expiryMinutes = defaultExpiryMinutes;
      return defaultExpiryMinutes;
    }
  }

  Future<void> setExpiryMinutes(int minutes) async {
    final normalized = minutes.clamp(0, 10080).toInt();
    final prefs = await _preferencesLoader();
    await prefs.setInt(clipboardExpiryKey, normalized);
    _expiryMinutes = normalized;
    await KeyboardPlatform.setClipboardSettings(
      enabled: await isEnabled,
      expiryMinutes: normalized,
    );
    await purgeExpired(minutes: normalized);
  }

  Future<void> syncNativeSettings() async {
    await KeyboardPlatform.setClipboardSettings(
      enabled: await isEnabled,
      expiryMinutes: await expiryMinutes,
    );
  }

  /// Removes expired, unpinned history. A zero timeout means never expire.
  Future<int> purgeExpired({int? minutes}) async {
    try {
      final ttl = minutes ?? await expiryMinutes;
      if (ttl <= 0) return 0;
      final cutoff = DateTime.now().subtract(Duration(minutes: ttl));
      final items = await _store.getClipboardHistory(limit: maxStoredItems);
      final expired = items.where((item) {
        return !item.isPinned &&
            item.id != null &&
            item.createdAt.isBefore(cutoff);
      });
      var removed = 0;
      for (final item in expired) {
        await _store.deleteItem(item.id!);
        removed++;
      }
      return removed;
    } catch (error, stackTrace) {
      debugPrint('[ClipboardService] Failed to purge expired history: $error');
      debugPrintStack(stackTrace: stackTrace);
      return 0;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (!enabled) stopWatching();
    final prefs = await _preferencesLoader();
    await prefs.setBool(_prefKey, enabled);
    await KeyboardPlatform.setClipboardSettings(
      enabled: enabled,
      expiryMinutes: await expiryMinutes,
    );
    if (enabled) {
      startWatching();
      unawaited(purgeExpired());
    } else {
      _lastText = null;
      stopWatching();
    }
  }

  void startWatching() {
    if (_isWatching) return;
    init();
    _isWatching = true;
    if (_foreground) _startPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    unawaited(_checkClipboard());
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      unawaited(_checkClipboard());
    });
  }

  void stopWatching() {
    _generation++;
    _isWatching = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _checkClipboard() {
    return _checkInFlight ??= _readAndStoreClipboard().whenComplete(() {
      _checkInFlight = null;
    });
  }

  Future<void> _readAndStoreClipboard() async {
    final generation = _generation;
    bool active() => _isWatching && _foreground && generation == _generation;
    try {
      final data = await _reader();
      if (!active()) return;
      final text = data?.text;
      if (text == null || text.isEmpty || text.length > 65536 || text == _lastText) return;

      if (await _store.hasDuplicate(text)) return;
      if (!active()) return;
      if (await _store.getItemCount() >= maxStoredItems) {
        final oldest = await _store.getClipboardHistory(limit: maxStoredItems);
        if (oldest.isNotEmpty) {
          final removable = oldest.lastWhere(
            (item) => !item.isPinned,
            orElse: () => oldest.last,
          );
          if (!removable.isPinned && removable.id != null) {
            await _store.deleteItem(removable.id!);
          } else { return; }
        }
      }
      if (!active()) return;
      await _store.insertClipboardItem(ClipboardItem(text: text));
      if (active()) _lastText = text;
    } catch (error, stackTrace) {
      debugPrint('[ClipboardService] Failed to store clipboard data: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<String> copyToClipboard(String text) async {
    await _writer(ClipboardData(text: text));
    _lastText = text;
    return text;
  }
}
