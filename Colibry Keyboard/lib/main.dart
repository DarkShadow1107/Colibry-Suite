import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/clipboard_provider.dart';
import 'providers/theme_provider.dart';
import 'services/clipboard_service.dart';
import 'services/database_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final clipboardStore = DatabaseService();
  final clipboardService = ClipboardService(store: clipboardStore);
  try {
    clipboardService.init();
    await clipboardService.syncNativeSettings();
    await clipboardService.purgeExpired();
    if (await clipboardService.isEnabled) {
      clipboardService.startWatching();
    }
  } catch (error, stackTrace) {
    // Storage or preference failures must not prevent the keyboard settings
    // app from opening. The service remains available for a later retry.
    debugPrint('[Keyboard] Clipboard startup failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            final provider = ClipboardProvider(store: clipboardStore);
            unawaited(provider.loadHistory());
            return provider;
          },
        ),
        ChangeNotifierProvider(
          create: (_) {
            final provider = KeyboardThemeProvider();
            unawaited(provider.loadTheme());
            return provider;
          },
        ),
        Provider<ClipboardService>(
          create: (_) => clipboardService,
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: const KeyboardApp(),
    ),
  );
}
