import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart' show ZenithAmbientBackground;
import '../../providers/theme_controller.dart';

class AnimatedGradientBg extends StatelessWidget {
  const AnimatedGradientBg({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = context.select(
      (ThemeController value) => value.currentEffectiveTheme,
    );
    return Scaffold(
      backgroundColor: theme.background,
      body: ZenithAmbientBackground(
        background: theme.background,
        primary: theme.primary,
        secondary: theme.secondary,
        tertiary: theme.tertiary,
        static: theme.isNothing,
        child: child,
      ),
    );
  }
}
