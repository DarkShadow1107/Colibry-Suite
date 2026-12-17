import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

class SettingsService extends ChangeNotifier {
  SettingsService();

  static const String _prefsKey = 'zenith_settings_v1';
  static const String _fileFallbackName = 'zenith_settings.json';

  AppSettings _settings = AppSettings();
  AppSettings get settings => _settings;
  Future<void> _saveTail = Future<void>.value();

  Future<void> load() async {
    AppSettings loaded = AppSettings();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = json.decode(raw) as Map<String, dynamic>;
        loaded = AppSettings.fromJson(decoded);
      } else {
        final file = await _fallbackFile();
        if (await file.exists()) {
          final contents = await file.readAsString();
          if (contents.trim().isNotEmpty) {
            loaded = AppSettings.fromJson(
              json.decode(contents) as Map<String, dynamic>,
            );
          }
        }
      }
    } catch (error) {
      debugPrint('SettingsService.load failed: $error');
    }
    _settings = loaded;
    notifyListeners();
  }

  Future<void> save() async {
    final result = _saveTail.then<void>((_) async {
      final encoded = json.encode(_settings.toJson());
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefsKey, encoded);
      } catch (error) {
        debugPrint('SettingsService.save (prefs) failed: $error');
      }
      try {
        final file = await _fallbackFile();
        final tmp = File(
          '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
        );
        try {
          await tmp.writeAsString(encoded, flush: true);
          try {
            await tmp.rename(file.path);
          } catch (_) {
            if (await file.exists()) await file.delete();
            await tmp.rename(file.path);
          }
        } finally {
          if (await tmp.exists()) {
            try {
              await tmp.delete();
            } catch (_) {}
          }
        }
      } catch (error) {
        debugPrint('SettingsService.save (file) failed: $error');
      }
    });
    _saveTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('SettingsService.save queue failed: $error\n$stack');
      },
    );
    await result;
  }

  Future<File> _fallbackFile() async {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_fileFallbackName');
  }

  Future<void> update(AppSettings Function(AppSettings) mutator) async {
    _settings = mutator(_settings.copy());
    notifyListeners();
    await save();
  }
}
