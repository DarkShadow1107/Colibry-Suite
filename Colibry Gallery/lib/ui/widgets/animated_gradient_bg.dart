import 'package:flutter/material.dart';
import 'package:zenith_ui/zenith_ui.dart' show ZenithAmbientBackground;
import '../theme/colors.dart';

class AnimatedGradientBg extends StatelessWidget {
  const AnimatedGradientBg({
    super.key,
    required this.child,
    required this.theme,
  });
  final Widget child;
  final ZenithThemeColors theme;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: theme.background,
    body: ZenithAmbientBackground(
      background: theme.background,
      primary: theme.primary,
      secondary: theme.secondary,
      tertiary: theme.tertiary,
      static: theme.background == const Color(0xFF000000),
      child: child,
    ),
  );
}
