import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/zenith_theme.dart';
import 'providers/converter_provider.dart';
import 'screens/home_screen.dart';
import 'services/settings_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  final settingsService = SettingsService();
  await settingsService.load();

  runApp(ZenithConverterApp(settingsService: settingsService));
}

class ZenithConverterApp extends StatelessWidget {
  final SettingsService settingsService;
  const ZenithConverterApp({super.key, required this.settingsService});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ChangeNotifierProvider(
          create: (_) => ConverterProvider(settingsService: settingsService),
        ),
      ],
      child: Consumer<SettingsService>(
        builder: (context, settings, _) {
          final themeColors =
              zenithThemes[settings.themeName] ??
              zenithThemes['Midnight Aurora']!;
          return MaterialApp(
            title: 'Converter',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(themeColors),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
