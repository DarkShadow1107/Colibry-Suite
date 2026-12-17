import 'package:flutter/material.dart';

import '../core/theme/colors.dart';
import '../services/storage_service.dart';

class ThemeController extends ChangeNotifier {
  final StorageService _storage;
  ThemeController(this._storage);

  String get currentTheme => _storage.theme;

  ZenithThemeColors get currentEffectiveTheme {
    final base = GlassColors.themes[_storage.theme] ??
        GlassColors.themes['Midnight Aurora']!;
    final flat = base.nothingFlattened();
    if (_storage.useCustomColor && !flat.isNothing) {
      final c = _storage.customColor;
      if (c != null) {
        return flat.withUserAccent(Color(c));
      }
    }
    return flat;
  }

  Future<void> setTheme(String name) async {
    await _storage.setTheme(name);
    notifyListeners();
  }

  Future<void> setUserColor(Color color) async {
    await _storage.setCustomColor(color.toARGB32());
    await _storage.setUseCustomColor(true);
    notifyListeners();
  }

  Future<void> clearUserColor() async {
    await _storage.setUseCustomColor(false);
    notifyListeners();
  }
}
