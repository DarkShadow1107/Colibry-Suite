import 'package:flutter/foundation.dart';
import '../ui/theme/colors.dart';
import '../services/settings_service.dart';

class ThemeSettings extends ChangeNotifier {
  final SettingsService _settingsService;
  String _currentThemeName = 'Midnight Aurora';
  ZenithThemeColors _currentTheme;

  ThemeSettings(this._settingsService)
    : _currentTheme = GlassColors.themes['Midnight Aurora']!;

  ZenithThemeColors get currentTheme => _currentTheme;
  String get currentThemeName => _currentThemeName;
  List<String> get themeNames => GlassColors.themes.keys.toList();
  Map<String, ZenithThemeColors> get allThemes => GlassColors.themes;

  Future<void> load() async {
    final saved = await _settingsService.getTheme();
    if (GlassColors.themes.containsKey(saved)) {
      _currentThemeName = saved;
      _currentTheme = GlassColors.themes[saved]!;
      notifyListeners();
    }
  }

  Future<void> setTheme(String name) async {
    if (_currentThemeName == name) return;
    if (!GlassColors.themes.containsKey(name)) return;
    _currentThemeName = name;
    _currentTheme = GlassColors.themes[name]!;
    await _settingsService.setTheme(name);
    notifyListeners();
  }
}
