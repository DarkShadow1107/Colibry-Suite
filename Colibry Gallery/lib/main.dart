import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'providers/theme_settings.dart';
import 'providers/gallery_provider.dart';
import 'services/settings_service.dart';
import 'services/media_service.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/colors.dart';
import 'ui/theme/text_styles.dart';
import 'ui/widgets/animated_gradient_bg.dart';
import 'ui/screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  FlutterError.onError = (details) {
    debugPrint('=== Flutter Error ===\n${details.exception}\n${details.stack}');
  };

  runZonedGuarded(() => runApp(const ZenithGalleryApp()), (error, stack) {
    debugPrint('=== Zone Error ===\n$error\n$stack');
  });
}

class ZenithGalleryApp extends StatelessWidget {
  const ZenithGalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsService = SettingsService();
    final mediaService = MediaService(settingsService);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeSettings(settingsService)),
        ChangeNotifierProvider(
          create: (_) => GalleryProvider(mediaService, settingsService),
        ),
      ],
      child: const GalleryHome(),
    );
  }
}

class GalleryHome extends StatefulWidget {
  const GalleryHome({super.key});

  @override
  State<GalleryHome> createState() => _GalleryHomeState();
}

class _GalleryHomeState extends State<GalleryHome> {
  bool _initialized = false;
  bool _initializing = false;
  int _initGeneration = 0;
  String? _initError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    if (!mounted || _initializing) return;
    _initializing = true;
    final generation = ++_initGeneration;
    final themeSettings = context.read<ThemeSettings>();
    final galleryProvider = context.read<GalleryProvider>();

    // Show the real shell immediately. Preferences, database setup, and
    // MediaStore work continue after the first frame.
    setState(() {
      _initialized = true;
      _initError = null;
    });
    unawaited(
      _finishBackgroundInit(
        themeSettings,
        galleryProvider,
        generation,
      ).whenComplete(() {
        if (mounted && generation == _initGeneration) {
          _initializing = false;
        }
      }),
    );
  }

  Future<void> _finishBackgroundInit(
    ThemeSettings themeSettings,
    GalleryProvider galleryProvider,
    int generation,
  ) async {
    try {
      await themeSettings.load();
      await galleryProvider.loadSettings();
      if (!mounted || generation != _initGeneration) return;
      if (galleryProvider.permissionGranted) {
        unawaited(galleryProvider.loadMedia());
      }
    } catch (e, stack) {
      debugPrint('Background initialization error: $e\n$stack');
      if (mounted && generation == _initGeneration) {
        setState(() {
          _initError = 'Failed to initialize. Please restart the app.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    if (!_initialized) {
      return _buildLoadingScreen(theme);
    }

    if (_initError != null) {
      return _buildErrorScreen(theme);
    }

    return MaterialApp(
      title: 'Gallery',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: AnimatedGradientBg(theme: theme, child: const HomeScreen()),
    );
  }

  Widget _buildLoadingScreen(ZenithThemeColors theme) {
    return MaterialApp(
      title: 'Gallery',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: Scaffold(
        backgroundColor: theme.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.image, size: 48, color: theme.secondary),
              const SizedBox(height: 16),
              Text(
                'COLIBRY GALLERY',
                style: TextStyle(
                  color: theme.secondary,
                  fontSize: 14,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 24),
              CircularProgressIndicator(color: theme.secondary, strokeWidth: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScreen(ZenithThemeColors theme) {
    return MaterialApp(
      title: 'Gallery',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: Scaffold(
        backgroundColor: theme.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  LucideIcons.alertTriangle,
                  size: 48,
                  color: GlassColors.accentPink,
                ),
                const SizedBox(height: 16),
                Text(
                  'Initialization Failed',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: GlassColors.accentPink,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'An error occurred while loading the app.',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _initialized = false;
                      _initError = null;
                    });
                    _init();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                  ),
                  child: Text(
                    'Retry',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
