import 'package:flutter/foundation.dart';

import '../core/theme/colors.dart';
import '../services/storage_service.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._storage);

  final StorageService _storage;

  String get currentTheme => _storage.theme;

  ZenithThemeColors get currentEffectiveTheme {
    return GlassColors.themes[currentTheme] ??
        GlassColors.themes['Midnight Aurora']!;
  }

  Future<void> setTheme(String name) async {
    await _storage.setTheme(name);
    notifyListeners();
  }
}
