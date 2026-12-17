import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'providers/clock_provider.dart';
import 'providers/alarm_provider.dart';
import 'providers/timer_provider.dart';
import 'providers/stopwatch_provider.dart';
import 'providers/theme_settings.dart';
import 'ui/widgets/bottom_nav_clock.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/alarm_screen.dart';
import 'ui/screens/stopwatch_screen.dart';
import 'ui/screens/timer_screen.dart';
import 'ui/screens/world_clock_screen.dart';
import 'ui/widgets/animated_gradient_bg.dart';
import 'ui/widgets/alarm_fire_sheet.dart';
import 'services/alarm_scheduler.dart';
import 'ui/theme/app_theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
String? _pendingAlarmId;
bool _alarmSheetOpen = false;
bool _alarmSheetPresentationScheduled = false;

void _handleAlarmFired(String alarmId) {
  if (alarmId.isEmpty) return;
  _pendingAlarmId = alarmId;
  _scheduleAlarmSheetPresentation();
}

void _scheduleAlarmSheetPresentation() {
  if (_alarmSheetOpen || _alarmSheetPresentationScheduled) return;
  _alarmSheetPresentationScheduled = true;
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    _alarmSheetPresentationScheduled = false;
    final alarmId = _pendingAlarmId;
    _pendingAlarmId = null;
    final context = navigatorKey.currentContext;
    if (alarmId == null) return;
    if (context == null || !context.mounted) {
      _pendingAlarmId = alarmId;
      return;
    }

    _alarmSheetOpen = true;
    try {
      await showModalBottomSheet(
        context: context,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (_) => AlarmFireSheet(alarmId: alarmId),
      );
    } finally {
      _alarmSheetOpen = false;
      if (_pendingAlarmId != null) _scheduleAlarmSheetPresentation();
    }
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;
  AlarmScheduler.onAlarmFired = _handleAlarmFired;
  runApp(const ZenithClockApp());
}

class ZenithClockApp extends StatelessWidget {
  const ZenithClockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeSettings()),
        ChangeNotifierProvider(create: (_) => ClockProvider()),
        ChangeNotifierProvider(create: (_) => AlarmProvider()),
        ChangeNotifierProvider(create: (_) => TimerProvider()),
        ChangeNotifierProvider(create: (_) => StopwatchProvider()),
      ],
      child: Builder(
        builder: (context) {
          final settings = context.read<ThemeSettings>();
          return FutureBuilder<void>(
            future: settings.ready,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return MaterialApp(
                  title: 'Clock',
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.build(ZenithThemeColors.all.first),
                  home: const _ThemeLoadingScreen(),
                );
              }

              return Consumer<ThemeSettings>(
                builder: (context, themeSettings, _) {
                  return MaterialApp(
                    title: 'Clock',
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.build(themeSettings.currentTheme),
                    navigatorKey: navigatorKey,
                    home: const MainShell(),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ThemeLoadingScreen extends StatelessWidget {
  const _ThemeLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    AlarmScreen(),
    StopwatchScreen(),
    TimerScreen(),
    WorldClockScreen(),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(context.read<AlarmProvider>().init());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleAlarmSheetPresentation();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const AnimatedGradientBackground(),
          _screens[_currentIndex],
        ],
      ),
      bottomNavigationBar: BottomNavClock(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}
