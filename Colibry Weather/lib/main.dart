import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/weather_provider.dart';
import 'providers/theme_settings.dart';
import 'ui/theme/colors.dart';
import 'ui/theme/app_theme.dart';
import 'ui/screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ZenithWeatherApp());
}

class ZenithWeatherApp extends StatefulWidget {
  const ZenithWeatherApp({super.key});

  @override
  State<ZenithWeatherApp> createState() => _ZenithWeatherAppState();
}

class _ZenithWeatherAppState extends State<ZenithWeatherApp> {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeSettings()),
        ChangeNotifierProxyProvider<ThemeSettings, WeatherProvider>(
          create: (_) => WeatherProvider(),
          update: (_, themeSettings, weatherProvider) {
            weatherProvider ??= WeatherProvider();
            return weatherProvider;
          },
        ),
      ],
      child: Consumer<ThemeSettings>(
        builder: (context, themeSettings, _) {
          return MaterialApp(
            title: 'Weather',
            debugShowCheckedModeBanner: false,
            theme: ZenithAppTheme.baseTheme,
            home: const _AppInitializer(),
            builder: (context, child) {
              return Container(
                decoration: const BoxDecoration(
                  color: GlassColors.background,
                ),
                child: child,
              );
            },
          );
        },
      ),
    );
  }
}

class _AppInitializer extends StatefulWidget {
  const _AppInitializer();

  @override
  State<_AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<_AppInitializer>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WeatherProvider>().initialize();
      _loadTheme();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (!mounted) return;
    final settings = context.read<ThemeSettings>();
    if (settings.brightnessMode == BrightnessMode.system) {
      (context as Element).markNeedsBuild();
    }
  }

  Future<void> _loadTheme() async {
    if (!mounted) return;
    await context.read<ThemeSettings>().load();
    if (!mounted) return;
    _applySystemUI();
  }

  void _applySystemUI() {
    final settings = context.read<ThemeSettings>();
    final isDark = settings.isDark;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    ));
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeSettings>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applySystemUI();
    });
    return const HomeScreen();
  }
}
