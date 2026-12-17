import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/high_refresh_rate.dart';
import 'core/theme/app_theme.dart';
import 'providers/settings_controller.dart';
import 'providers/theme_controller.dart';
import 'services/storage_service.dart';
import 'ui/screens/pdf_screen.dart';
import 'ui/widgets/animated_gradient_bg.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  // Ask the OS for the highest available refresh rate (90/120/144 Hz).
  unawaited(HighRefreshRate.requestHighRefreshRate());

  final storage = await StorageService.instance();

  runApp(ZenithPdfApp(storage: storage));
}

class ZenithPdfApp extends StatelessWidget {
  final StorageService storage;
  const ZenithPdfApp({super.key, required this.storage});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>(
          create: (_) => ThemeController(storage),
        ),
        ChangeNotifierProvider<SettingsController>(
          create: (_) => SettingsController(storage),
        ),
      ],
      child: Consumer<ThemeController>(
        builder: (context, controller, child) {
          return MaterialApp(
            title: 'PDF',
            debugShowCheckedModeBanner: false,
            theme: GlassTheme.darkTheme,
            home: const AnimatedGradientBg(child: PdfScreen()),
          );
        },
      ),
    );
  }
}
