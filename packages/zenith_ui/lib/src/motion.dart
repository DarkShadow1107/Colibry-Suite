import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'theme/theme_controller.dart';

/// Shared motion presets (DESIGN_LANGUAGE.md section 7).
///
/// All transitions are fade + small slide (max 20px). Nothing bounces,
/// rotates, or flies across the screen.
extension ZenithMotion on Widget {
  /// App-shell entrance: fade in + slide down 0.2.
  Widget get shellEnter => _ZenithEntrance(
    child: this,
    delay: Duration.zero,
    duration: 400.ms,
    slideBegin: -0.2,
  );

  /// Content-card entrance with a small delay.
  Widget get cardEnter => _ZenithEntrance(
    child: this,
    delay: 100.ms,
    duration: 550.ms,
    slideBegin: 0.05,
  );

  /// Staggered list item.
  Widget itemEnter(int index) => _ZenithEntrance(
    child: this,
    delay: (50 * index.clamp(0, 6)).ms,
    duration: 400.ms,
    slideBegin: 0.04,
  );

  /// Respects the global reduce-motion toggle.
  Widget motionAware(BuildContext context) => ZenithMotionGate(child: this);
}

/// Returns true when either the user preference or the platform accessibility
/// setting asks Flutter to avoid non-essential motion.
bool zenithReduceMotionOf(BuildContext context) {
  if (MediaQuery.maybeOf(context)?.disableAnimations == true) return true;
  try {
    return context.select((ThemeController controller) => controller.reduceMotion);
  } on ProviderNotFoundException {
    return false;
  }
}

/// Pauses ticker-driven animations for custom app widgets.
class ZenithMotionGate extends StatelessWidget {
  final Widget child;

  const ZenithMotionGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TickerMode(enabled: !zenithReduceMotionOf(context), child: child);
  }
}

class _ZenithEntrance extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double slideBegin;

  const _ZenithEntrance({
    required this.child,
    required this.delay,
    required this.duration,
    required this.slideBegin,
  });

  @override
  Widget build(BuildContext context) {
    if (zenithReduceMotionOf(context)) return child;
    return child
        .animate()
        .fadeIn(duration: duration, delay: delay)
        .slideY(begin: slideBegin, duration: duration, curve: Curves.easeOut);
  }
}
