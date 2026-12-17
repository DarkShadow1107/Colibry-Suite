import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart' show ZenithAmbientBackground;
import '../../providers/theme_settings.dart';

class AnimatedGradientBackground extends StatelessWidget {
  const AnimatedGradientBackground({super.key, this.child});
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final theme = context.select((ThemeSettings value) => value.currentTheme);
    return ZenithAmbientBackground(
        background: theme.background,
        primary: theme.primary,
        secondary: theme.secondary,
        tertiary: theme.tertiary,
        static: theme.background == const Color(0xFF000000),
        child: child);
  }
}
