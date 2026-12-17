import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'providers/file_provider.dart';
import 'providers/theme_settings.dart';
import 'services/file_service.dart';
import 'services/settings_service.dart';
import 'services/temp_files.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/colors.dart';
import 'ui/theme/text_styles.dart';
import 'ui/widgets/animated_gradient_bg.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/permission_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    debugPrint('=== Flutter Error ===\n${details.exception}\n${details.stack}');
  };

  runZonedGuarded(() => runApp(const ZenithFilesApp()), (error, stack) {
    debugPrint('=== Zone Error ===\n$error\n$stack');
  });
}

enum _AppState { loading, permission, home, error }

class ZenithFilesApp extends StatelessWidget {
  const ZenithFilesApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsService = SettingsService();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeSettings(settingsService)),
        ChangeNotifierProvider(create: (_) => FileProvider(settingsService)),
      ],
      child: const FilesHome(),
    );
  }
}

class FilesHome extends StatefulWidget {
  const FilesHome({super.key});

  @override
  State<FilesHome> createState() => _FilesHomeState();
}

class _FilesHomeState extends State<FilesHome> {
  _AppState _state = _AppState.loading;
  bool _permissionRetry = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    try {
      // Housekeeping runs before the UI: old open/install staging files are
      // removed, then the trash is purged with the saved retention policy.
      unawaited(TempFiles.purgeStale());
      final themeSettings = context.read<ThemeSettings>();
      final fileProvider = context.read<FileProvider>();
      await Future.wait([themeSettings.load(), fileProvider.loadSettings()]);
      unawaited(fileProvider.purgeTrash());

      final hasPermission = await FileService.hasStoragePermission();
      if (!mounted) return;

      if (hasPermission) {
        _enterHome(fileProvider);
      } else {
        setState(() {
          _state = _AppState.permission;
        });
        final granted = await FileService.requestStoragePermission();
        if (!mounted) return;
        if (granted) {
          _enterHome(fileProvider);
        } else {
          setState(() {
            _state = _AppState.permission;
            _permissionRetry = true;
          });
        }
      }
    } catch (e, stack) {
      debugPrint('Initialization error: $e\n$stack');
      if (mounted) {
        setState(() {
          _state = _AppState.error;
        });
      }
    }
  }

  void _onPermissionGranted() {
    final fileProvider = context.read<FileProvider>();
    fileProvider.invalidateCache();
    _enterHome(fileProvider);
  }

  void _enterHome(FileProvider fileProvider) {
    if (!mounted) return;
    setState(() {
      _state = _AppState.home;
    });
    unawaited(
      fileProvider.loadDirectory(fileProvider.currentPath).catchError((e) {
        debugPrint('Initial directory load failed: $e');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    switch (_state) {
      case _AppState.loading:
        return _buildLoadingScreen(theme);
      case _AppState.error:
        return _buildErrorScreen(theme);
      case _AppState.permission:
        return PermissionScreen(
          key: ValueKey(_permissionRetry),
          isRetry: _permissionRetry,
          onGranted: _onPermissionGranted,
        );
      case _AppState.home:
        return MaterialApp(
          title: 'Files',
          debugShowCheckedModeBanner: false,
          theme: GlassTheme.darkTheme,
          home: AnimatedGradientBg(theme: theme, child: const HomeScreen()),
        );
    }
  }

  Widget _buildLoadingScreen(ZenithThemeColors theme) {
    return MaterialApp(
      title: 'Files',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: Scaffold(
        backgroundColor: theme.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_outlined, size: 48, color: theme.secondary),
              const SizedBox(height: 16),
              Text(
                'COLIBRY FILES',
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
      title: 'Files',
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
                      _state = _AppState.loading;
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
