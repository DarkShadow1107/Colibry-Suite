import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- Enums ---
/// Unified visual families inspired by the best parts of One UI, Pixel/Material
/// and Zenith, while keeping the original styles as migration-safe options.
enum AppThemeStyle { frostedGlass, oneUI, pixel, material, zenith, custom }

enum ThemeBrightness { system, light, dark }

enum AnimStyle { standard, smooth, bouncy }

enum CallBgStyle { gradient, pulse, wave, particles, aurora, mesh, custom }

extension CallBgStyleX on CallBgStyle {
  String get label {
    switch (this) {
      case CallBgStyle.gradient:
        return 'Gradient Flow';
      case CallBgStyle.pulse:
        return 'Pulse Rings';
      case CallBgStyle.wave:
        return 'Audio Wave';
      case CallBgStyle.particles:
        return 'Particles';
      case CallBgStyle.aurora:
        return 'Aurora Borealis';
      case CallBgStyle.mesh:
        return 'Mesh Gradient';
      case CallBgStyle.custom:
        return 'Custom';
    }
  }

  IconData get icon {
    switch (this) {
      case CallBgStyle.gradient:
        return Icons.gradient;
      case CallBgStyle.pulse:
        return Icons.radio_button_checked;
      case CallBgStyle.wave:
        return Icons.waves;
      case CallBgStyle.particles:
        return Icons.bubble_chart;
      case CallBgStyle.aurora:
        return Icons.nights_stay;
      case CallBgStyle.mesh:
        return Icons.grid_4x4;
      case CallBgStyle.custom:
        return Icons.image;
    }
  }
}

extension AnimStyleX on AnimStyle {
  String get label {
    switch (this) {
      case AnimStyle.standard:
        return 'Standard';
      case AnimStyle.smooth:
        return 'Smooth';
      case AnimStyle.bouncy:
        return 'Bouncy';
    }
  }

  IconData get icon {
    switch (this) {
      case AnimStyle.standard:
        return Icons.animation;
      case AnimStyle.smooth:
        return Icons.waves;
      case AnimStyle.bouncy:
        return Icons.recycling;
    }
  }

  Curve get curve {
    switch (this) {
      case AnimStyle.standard:
        return Curves.easeInOut;
      case AnimStyle.smooth:
        return Curves.easeOutCubic;
      case AnimStyle.bouncy:
        return Curves.elasticOut;
    }
  }

  Duration pageTransition([Duration base = const Duration(milliseconds: 250)]) {
    switch (this) {
      case AnimStyle.standard:
        return base;
      case AnimStyle.smooth:
        return base * 1.6;
      case AnimStyle.bouncy:
        return base * 1.3;
    }
  }
}

// --- Extensions ---
extension ThemeBrightnessX on ThemeBrightness {
  String get label {
    switch (this) {
      case ThemeBrightness.system:
        return 'System';
      case ThemeBrightness.light:
        return 'Light';
      case ThemeBrightness.dark:
        return 'Dark';
    }
  }

  IconData get icon {
    switch (this) {
      case ThemeBrightness.system:
        return Icons.settings_brightness;
      case ThemeBrightness.light:
        return Icons.light_mode;
      case ThemeBrightness.dark:
        return Icons.dark_mode;
    }
  }
}

// --- Accent palette ---
const List<Color> accentPalette = [
  Color(0xFF0381FE),
  Color(0xFF7C4DFF),
  Color(0xFF00C853),
  Color(0xFFFF5722),
  Color(0xFFE91E63),
  Color(0xFF00BCD4),
  Color(0xFFFF9800),
  Color(0xFF9C27B0),
  Color(0xFF3F51B5),
  Color(0xFF009688),
  Color(0xFFD32F2F),
  Color(0xFFFF6D00),
];

// --- Theme Service ---
class ThemeService extends ChangeNotifier {
  static const _kStyle = 't_style',
      _kBright = 't_bright',
      _kAccent = 't_accent',
      _kAnim = 't_anim',
      _kSpeed = 't_speed',
      _kCallBg = 't_callbg',
      _kCallBgPath = 't_callbg_path';

  SharedPreferences? _p;
  AppThemeStyle _style = AppThemeStyle.frostedGlass;
  ThemeBrightness _brightness = ThemeBrightness.system;
  AnimStyle _anim = AnimStyle.standard;
  Color _accent = accentPalette[0];
  double _speed = 1.0;
  CallBgStyle _callBg = CallBgStyle.gradient;
  String? _customCallBgPath;

  AppThemeStyle get style => _style;
  ThemeBrightness get brightness => _brightness;
  AnimStyle get animStyle => _anim;
  Color get accentColor => _accent;
  double get animSpeed => _speed;
  CallBgStyle get callBgStyle => _callBg;
  String? get customCallBgPath => _customCallBgPath;

  IconData get styleIcon {
    switch (_style) {
      case AppThemeStyle.frostedGlass:
        return Icons.blur_on;
      case AppThemeStyle.oneUI:
        return Icons.auto_awesome;
      case AppThemeStyle.pixel:
        return Icons.auto_awesome_mosaic;
      case AppThemeStyle.material:
        return Icons.layers;
      case AppThemeStyle.zenith:
        return Icons.nightlight_round;
      case AppThemeStyle.custom:
        return Icons.palette;
    }
  }

  ThemeMode get themeMode {
    switch (_brightness) {
      case ThemeBrightness.system:
        return ThemeMode.system;
      case ThemeBrightness.light:
        return ThemeMode.light;
      case ThemeBrightness.dark:
        return ThemeMode.dark;
    }
  }

  bool get isFrostedGlass => _style == AppThemeStyle.frostedGlass;
  bool get isMaterial => _style == AppThemeStyle.material;
  bool get isCustom => _style == AppThemeStyle.custom;
  bool get isGlassTheme => isFrostedGlass;

  String get themeLabel {
    switch (_style) {
      case AppThemeStyle.frostedGlass:
        return 'Frosted Glass';
      case AppThemeStyle.oneUI:
        return 'One UI';
      case AppThemeStyle.pixel:
        return 'Pixel';
      case AppThemeStyle.material:
        return 'Material UI';
      case AppThemeStyle.zenith:
        return 'Zenith';
      case AppThemeStyle.custom:
        return 'Customize';
    }
  }

  String get themeTagline {
    switch (_style) {
      case AppThemeStyle.frostedGlass:
        return 'Apple-style blur panels';
      case AppThemeStyle.oneUI:
        return 'Samsung-inspired comfort and clarity';
      case AppThemeStyle.pixel:
        return 'Google-inspired Material You';
      case AppThemeStyle.material:
        return 'Google Material Design 3';
      case AppThemeStyle.zenith:
        return 'Aurora surfaces built for Zenith';
      case AppThemeStyle.custom:
        return 'Custom look & feel';
    }
  }

  ThemeVariant get currentTheme {
    switch (_style) {
      case AppThemeStyle.frostedGlass:
        return _frostedGlass;
      case AppThemeStyle.oneUI:
        return _oneUI;
      case AppThemeStyle.pixel:
        return _materialUI;
      case AppThemeStyle.material:
        return _materialUI;
      case AppThemeStyle.zenith:
        return _zenith;
      case AppThemeStyle.custom:
        return _customTheme;
    }
  }

  // =====================================================
  // 1. FROSTED GLASS (Apple iOS — translucent blur)
  // =====================================================
  ThemeVariant get _frostedGlass {
    final accent = _accent;
    return ThemeVariant(
      light: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0x14F2F2F7),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          color: const Color(0x80FFFFFF),
          surfaceTintColor: const Color(0x80FFFFFF),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0x4DFFFFFF),
          indicatorColor: accent.withAlpha(60),
          elevation: 0,
          height: 72,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0x14F2F2F7),
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        iconTheme: IconThemeData(color: accent),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(iconColor: WidgetStateProperty.all(accent)),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: const Color(0x99FFFFFF),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0x99FFFFFF),
          elevation: 0.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
      dark: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF0A0E14),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          color: const Color(0x35FFFFFF),
          surfaceTintColor: const Color(0x35FFFFFF),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          indicatorColor: accent.withAlpha(100),
          elevation: 0,
          height: 72,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF0A0E14),
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        iconTheme: IconThemeData(color: accent),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(iconColor: WidgetStateProperty.all(accent)),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          elevation: 0.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
    );
  }

  // =====================================================
  // 2. MATERIAL UI (Google Material 3)
  // =====================================================
  ThemeVariant get _materialUI {
    final accent = _accent;
    return ThemeVariant(
      light: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFFFEFBFF),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.white,
          surfaceTintColor: Colors.white,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: accent.withAlpha(30),
          surfaceTintColor: Colors.white,
          elevation: 0.0,
          height: 80,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFFFEFBFF),
          elevation: 0.0,
          scrolledUnderElevation: 1,
          titleTextStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF5C5C5C)),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(
            iconColor: WidgetStateProperty.all(const Color(0xFF5C5C5C)),
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          elevation: 0.0,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0.0,
        ),
      ),
      dark: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF121214),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(30),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: const Color(0xFF3A3D40),
          surfaceTintColor: const Color(0xFF3A3D40),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF1E2024),
          indicatorColor: accent.withAlpha(60),
          surfaceTintColor: const Color(0xFF1E2024),
          elevation: 0.0,
          height: 80,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF121214),
          elevation: 0.0,
          scrolledUnderElevation: 1,
          titleTextStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFCCCCCC)),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(
            iconColor: WidgetStateProperty.all(const Color(0xFFCCCCCC)),
          ),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: const Color(0xFF3A3D40),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          elevation: 0.0,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xFF3A3D40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 3,
        ),
      ),
    );
  }

  // =====================================================
  // 3. ONE UI (Samsung-inspired, spacious and tactile)
  // =====================================================
  ThemeVariant get _oneUI {
    final accent = _accent;
    return ThemeVariant(
      light: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFFF6F8FC),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: accent.withAlpha(35),
          height: 76,
          elevation: 0,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF6F8FC),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
      ),
      dark: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF101318),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFF1C222B),
          surfaceTintColor: const Color(0xFF1C222B),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF171B21),
          indicatorColor: accent.withAlpha(70),
          height: 76,
          elevation: 0,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101318),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
      ),
    );
  }

  // =====================================================
  // 4. ZENITH (aurora accent, high-contrast phone surfaces)
  // =====================================================
  ThemeVariant get _zenith {
    final accent = _accent;
    return ThemeVariant(
      light: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFFF7FAFF),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFFF0F5FF),
          indicatorColor: accent.withAlpha(45),
          height: 74,
          elevation: 0,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7FAFF),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      dark: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF07111F),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFF102238),
          surfaceTintColor: const Color(0xFF102238),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF0B1A2D),
          indicatorColor: accent.withAlpha(85),
          height: 74,
          elevation: 0,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF07111F),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
    );
  }

  // =====================================================
  // 3. CUSTOM (user-personalized)
  // =====================================================
  ThemeVariant get _customTheme {
    final accent = _accent;
    return ThemeVariant(
      light: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0x14F2F2F7),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          color: const Color(0x80FFFFFF),
          surfaceTintColor: const Color(0x80FFFFFF),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0x4DFFFFFF),
          indicatorColor: accent.withAlpha(60),
          elevation: 0,
          height: 72,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0x14F2F2F7),
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        iconTheme: IconThemeData(color: accent),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(iconColor: WidgetStateProperty.all(accent)),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: const Color(0x99FFFFFF),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0x99FFFFFF),
          elevation: 0.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
      dark: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: accent,
        scaffoldBackgroundColor: const Color(0xFF0A0E14),
        cardTheme: CardThemeData(
          elevation: 0.0,
          shadowColor: Colors.black.withAlpha(0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          color: const Color(0x35FFFFFF),
          surfaceTintColor: const Color(0x35FFFFFF),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          indicatorColor: accent.withAlpha(100),
          elevation: 0,
          height: 72,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF0A0E14),
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: accent,
          elevation: 2.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        iconTheme: IconThemeData(color: accent),
        iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(iconColor: WidgetStateProperty.all(accent)),
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xB31C1C1E),
          elevation: 0.0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
      ),
    );
  }

  // --- Persistence ---
  Future<void> initialize() async {
    _p = await SharedPreferences.getInstance();
    _style = AppThemeStyle.values.firstWhere(
      (e) => e.name == _p?.getString(_kStyle),
      orElse: () => AppThemeStyle.frostedGlass,
    );
    _brightness = ThemeBrightness.values.firstWhere(
      (e) => e.name == _p?.getString(_kBright),
      orElse: () => ThemeBrightness.system,
    );
    _anim = AnimStyle.values.firstWhere(
      (e) => e.name == _p?.getString(_kAnim),
      orElse: () => AnimStyle.standard,
    );
    final c = _p?.getInt(_kAccent);
    if (c != null) _accent = Color(c);
    _speed = _p?.getDouble(_kSpeed) ?? 1.0;
    _callBg = CallBgStyle.values.firstWhere(
      (e) => e.name == _p?.getString(_kCallBg),
      orElse: () => CallBgStyle.gradient,
    );
    _customCallBgPath = _p?.getString(_kCallBgPath);
    notifyListeners();
  }

  Future<void> setStyle(AppThemeStyle s) async {
    _style = s;
    await _p?.setString(_kStyle, s.name);
    notifyListeners();
  }

  Future<void> setBrightness(ThemeBrightness b) async {
    _brightness = b;
    await _p?.setString(_kBright, b.name);
    notifyListeners();
  }

  Future<void> setAnimStyle(AnimStyle a) async {
    _anim = a;
    await _p?.setString(_kAnim, a.name);
    notifyListeners();
  }

  Future<void> setAccentColor(Color c) async {
    _accent = c;
    await _p?.setInt(_kAccent, c.toARGB32());
    notifyListeners();
  }

  Future<void> setAnimSpeed(double s) async {
    _speed = s;
    await _p?.setDouble(_kSpeed, s);
    notifyListeners();
  }

  Future<void> setCallBgStyle(CallBgStyle s) async {
    _callBg = s;
    await _p?.setString(_kCallBg, s.name);
    notifyListeners();
  }

  Future<void> setCustomCallBgPath(String? path) async {
    _customCallBgPath = path;
    if (path != null) {
      await _p?.setString(_kCallBgPath, path);
    } else {
      await _p?.remove(_kCallBgPath);
    }
    notifyListeners();
  }
}

class ThemeVariant {
  final ThemeData light, dark;
  const ThemeVariant({required this.light, required this.dark});
}

final themeService = ThemeService();
