import 'package:flutter/material.dart';
import 'ui/theme/app_theme.dart';
import 'ui/screens/control_center_screen.dart';

class KeyboardApp extends StatelessWidget {
  const KeyboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Keyboard',
      debugShowCheckedModeBanner: false,
      theme: KeyboardAppTheme.lightTheme,
      darkTheme: KeyboardAppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const ControlCenterScreen(),
    );
  }
}
