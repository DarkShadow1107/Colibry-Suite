import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'providers/notes_provider.dart';
import 'providers/folders_provider.dart';
import 'providers/theme_settings.dart';
import 'services/reminder_service.dart';
import 'services/settings_service.dart';
import 'services/notes_service.dart';
import 'ui/theme/app_theme.dart';
import 'ui/theme/colors.dart';
import 'ui/theme/text_styles.dart';
import 'ui/widgets/animated_gradient_bg.dart';
import 'ui/screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    debugPrint('=== Flutter Error ===\n${details.exception}\n${details.stack}');
  };

  runZonedGuarded(() => runApp(const ZenithNotesApp()), (error, stack) {
    debugPrint('=== Zone Error ===\n$error\n$stack');
  });
}

class ZenithNotesApp extends StatelessWidget {
  const ZenithNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsService = SettingsService();
    final notesService = NotesService(settingsService);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeSettings(settingsService)),
        ChangeNotifierProvider(
          create: (_) => NotesProvider(notesService, settingsService),
        ),
        ChangeNotifierProvider(
          create: (context) => FoldersProvider(
            notesService,
            onFoldersDeleted: context
                .read<NotesProvider>()
                .reassignNotesFromFolders,
          ),
        ),
      ],
      child: const NotesHome(),
    );
  }
}

class NotesHome extends StatefulWidget {
  const NotesHome({super.key});

  @override
  State<NotesHome> createState() => _NotesHomeState();
}

class _NotesHomeState extends State<NotesHome> {
  bool _initialized = false;
  String? _initError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    try {
      final themeSettings = context.read<ThemeSettings>();
      final notesProvider = context.read<NotesProvider>();
      final foldersProvider = context.read<FoldersProvider>();
      await Future.wait([ReminderService.init(), themeSettings.load()]);
      await notesProvider.load();
      await foldersProvider.load();
      await notesProvider.clearMissingFolderReferences(
        foldersProvider.allFolders.map((folder) => folder.id).toSet(),
      );
      if (mounted) {
        setState(() => _initialized = true);
      }
    } catch (e, stack) {
      debugPrint('Initialization error: $e\n$stack');
      if (mounted) {
        setState(() {
          _initialized = true;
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
      title: 'Notes',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: AnimatedGradientBg(theme: theme, child: const HomeScreen()),
    );
  }

  Widget _buildLoadingScreen(ZenithThemeColors theme) {
    return MaterialApp(
      title: 'Notes',
      debugShowCheckedModeBanner: false,
      theme: GlassTheme.darkTheme,
      home: Scaffold(
        backgroundColor: theme.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.edit_note_outlined, size: 48, color: theme.secondary),
              const SizedBox(height: 16),
              Text(
                'COLIBRY NOTES',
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
      title: 'Notes',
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
                  onPressed: () => setState(() {
                    _initialized = false;
                    _initError = null;
                    _init();
                  }),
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
