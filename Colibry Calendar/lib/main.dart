import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/calendar_provider.dart';
import 'providers/event_provider.dart';
import 'providers/theme_settings.dart';
import 'ui/theme/app_theme.dart';
import 'ui/screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeSettings = ThemeSettings();
  final calendarProvider = CalendarProvider();
  final eventProvider = EventProvider();
  await Future.wait([
    themeSettings.loadSettings(),
    calendarProvider.loadState(),
    eventProvider.loadEvents(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: calendarProvider),
        ChangeNotifierProvider.value(value: eventProvider),
        ChangeNotifierProvider.value(value: themeSettings),
      ],
      child: const ZenithCalendarApp(),
    ),
  );
}

class ZenithCalendarApp extends StatelessWidget {
  const ZenithCalendarApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();

    return MaterialApp(
      title: 'Calendar',
      debugShowCheckedModeBanner: false,
      theme: ZenithAppTheme.getTheme(
        themeSettings.currentTheme,
        mode: themeSettings.themeMode,
      ),
      home: const HomeScreen(),
    );
  }
}
