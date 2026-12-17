import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../motion.dart';
import 'ambient_background.dart';

class AnimatedGradientBg extends StatelessWidget {
  const AnimatedGradientBg({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = zenithThemeOf(context);
    return Scaffold(
      backgroundColor: theme.background,
      body: ZenithAmbientBackground(
        background: theme.background,
        primary: theme.palette.primary,
        secondary: theme.palette.secondary,
        tertiary: theme.palette.tertiary,
        static: theme.palette.isNothing,
        reduceMotion: zenithReduceMotionOf(context),
        child: child,
      ),
    );
  }
}
