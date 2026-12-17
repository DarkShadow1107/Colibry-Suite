import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import 'providers/vault_controller.dart';
import 'ui/screens/app_shell.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/unlock_screen.dart';
import 'ui/widgets/vault_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeController()),
        ChangeNotifierProvider(create: (_) => VaultController()),
      ],
      child: const ZenithPasswordManagerApp(),
    ),
  );
}

class ZenithPasswordManagerApp extends StatefulWidget {
  const ZenithPasswordManagerApp({super.key});

  @override
  State<ZenithPasswordManagerApp> createState() =>
      _ZenithPasswordManagerAppState();
}

class _ZenithPasswordManagerAppState extends State<ZenithPasswordManagerApp> {
  bool _initialized = false;
  String? _initializationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    try {
      await Future.wait([
        context.read<ThemeController>().init(),
        context.read<VaultController>().init(),
      ]);
      if (mounted) setState(() => _initialized = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _initialized = true;
          _initializationError = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    final vaultState = context.select<VaultController, VaultState>(
      (vault) => vault.state,
    );
    final theme = themeController.theme;

    return MaterialApp(
      title: 'Password Manager',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(theme),
      home: AnimatedGradientBg(
        child: !_initialized
            ? const _LaunchScreen()
            : _initializationError != null
            ? _InitializationError(message: _initializationError!)
            : _VaultGate(state: vaultState),
      ),
    );
  }

  ThemeData _buildTheme(ZenithThemeColors theme) {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: theme.background,
      colorScheme: base.colorScheme.copyWith(
        primary: theme.primary,
        secondary: theme.secondary,
        surface: theme.backgroundCard,
        onSurface: GlassColors.textPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: theme.secondary,
        selectionColor: theme.secondary.withValues(alpha: 0.26),
        selectionHandleColor: theme.secondary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // glassWhite is already translucent white (0x10FFFFFF). Scaling it
        // with withValues(alpha:) would REPLACE its alpha and turn the field
        // almost white, hiding the white text.
        fillColor: GlassColors.glassWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        labelStyle: GlassTextStyles.bodyMedium.copyWith(
          color: GlassColors.textSecondary,
        ),
        floatingLabelStyle: GlassTextStyles.bodySmall.copyWith(
          color: theme.secondary,
        ),
        prefixIconColor: theme.secondary,
        suffixIconColor: GlassColors.textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: GlassColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: GlassColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: theme.secondary, width: 1.2),
        ),
        hintStyle: GlassTextStyles.bodyMedium.copyWith(
          color: GlassColors.textMuted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: GlassTextStyles.bodyMedium,
      ),
    );
  }
}

class _VaultGate extends StatelessWidget {
  final VaultState state;

  const _VaultGate({required this.state});

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case VaultState.setup:
        return const OnboardingScreen();
      case VaultState.locked:
        return const UnlockScreen();
      case VaultState.unlocked:
        return const AppShell();
      case VaultState.loading:
        return const _LaunchScreen();
    }
  }
}

class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VaultMark(color: theme.secondary, size: 64),
            const SizedBox(height: 18),
            Text(
              'COLIBRY PASSWORD MANAGER',
              style: GlassTextStyles.titleSmall.copyWith(letterSpacing: 3),
            ),
            const SizedBox(height: 8),
            Text(
              'LOCAL-FIRST SECURITY',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: theme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InitializationError extends StatelessWidget {
  final String message;

  const _InitializationError({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: VaultPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: theme.tertiary,
                  size: 42,
                ),
                const SizedBox(height: 16),
                Text(
                  'Could not open Password Manager',
                  style: GlassTextStyles.titleSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'The secure storage service did not respond. Restart the app and try again.',
                  textAlign: TextAlign.center,
                  style: GlassTextStyles.bodyMedium,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GlassTextStyles.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
