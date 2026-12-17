import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/zenith_colors.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = EdgeInsets.zero,
    this.radius = 20,
    this.fillColor = GlassColors.glassWhite,
    this.borderColor = GlassColors.glassBorder,
    this.borderWidth = 0.5,
    this.shadow = false,
    this.onTap,
    this.height,
    this.width,
    this.gradient,
  });

  factory GlassCard.solid({
    Key? key,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    EdgeInsetsGeometry margin = EdgeInsets.zero,
    double radius = 20,
    Color fillColor = GlassColors.backgroundCard,
    bool shadow = false,
    required Widget child,
  }) => GlassCard(
    key: key,
    padding: padding,
    margin: margin,
    radius: radius,
    fillColor: fillColor,
    borderWidth: 0,
    shadow: shadow,
    child: child,
  );

  factory GlassCard.tap({
    Key? key,
    required VoidCallback onTap,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    EdgeInsetsGeometry margin = EdgeInsets.zero,
    double radius = 20,
    required Widget child,
  }) => GlassCard(
    key: key,
    padding: padding,
    margin: margin,
    radius: radius,
    onTap: onTap,
    child: child,
  );

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final bool shadow;
  final VoidCallback? onTap;
  final double? height;
  final double? width;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final rrect = BorderRadius.circular(radius);

    final decoration = BoxDecoration(
      gradient: gradient,
      color: gradient == null ? fillColor : null,
      borderRadius: rrect,
      border: borderWidth > 0
          ? Border.all(color: borderColor, width: borderWidth)
          : null,
      boxShadow: shadow
          ? [
              BoxShadow(
                color: GlassColors.glassShadow,
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    );

    Widget body = Container(
      height: height,
      width: width,
      decoration: decoration,
      child: ClipRRect(
        borderRadius: rrect,
        child: Padding(padding: padding, child: child),
      ),
    );

    if (onTap != null) {
      body = Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: rrect, onTap: onTap, child: body),
      );
    }

    if (margin == EdgeInsets.zero) return body;
    return Padding(padding: margin, child: body);
  }
}

class AppBackdrop extends StatefulWidget {
  const AppBackdrop({super.key});

  @override
  State<AppBackdrop> createState() => _AppBackdropState();
}

class _AppBackdropState extends State<AppBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Detect "Nothing" theme by checking the background against the known swatch.
    final isNothing = theme.scaffoldBackgroundColor == const Color(0xFF000000);
    if (isNothing) {
      return const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xFF000000)),
        child: SizedBox.expand(),
      );
    }
    final top = Color.lerp(
      scheme.primary,
      Colors.black,
      0.82,
    )!.withValues(alpha: 0.18);
    final base = theme.scaffoldBackgroundColor;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = _controller.value * 2 * pi;
        final dx = cos(angle) * 0.8;
        final dy = sin(angle) * 0.8;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(dx, dy),
              end: Alignment(-dx, -dy),
              colors: [top, base, top],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
