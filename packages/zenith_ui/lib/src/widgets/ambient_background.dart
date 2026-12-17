import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A repaint-only backdrop shared by apps with different local palette types.
/// Foreground content never participates in the decorative animation's paint.
class ZenithAmbientBackground extends StatefulWidget {
  const ZenithAmbientBackground({
    super.key,
    required this.background,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    this.child,
    this.static = false,
    this.reduceMotion = false,
  });

  final Color background, primary, secondary, tertiary;
  final Widget? child;
  final bool static, reduceMotion;

  @override
  State<ZenithAmbientBackground> createState() => _AmbientState();
}

class _AmbientState extends State<ZenithAmbientBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _clock;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  void _sync() {
    final animate =
        _foreground &&
        !widget.static &&
        !widget.reduceMotion &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context);
    if (!animate) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant ZenithAmbientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _AmbientPainter(_clock, widget)),
          ),
        ),
      ),
      if (widget.child != null)
        RepaintBoundary(child: widget.child!)
      else
        const SizedBox.expand(),
    ],
  );
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter(this.clock, this.palette) : super(repaint: clock);
  final Animation<double> clock;
  final ZenithAmbientBackground palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(palette.background, BlendMode.srcOver);
    if (palette.static) return;
    final t = clock.value * math.pi * 2;
    final colors = [palette.primary, palette.tertiary, palette.secondary];
    final centers = [
      Offset(
        size.width * (.3 + math.sin(t) * .15),
        size.height * (.35 + math.cos(t) * .15),
      ),
      Offset(
        size.width * (.7 + math.cos(t + math.pi / 2) * .2),
        size.height * (.65 + math.sin(t + math.pi / 2) * .2),
      ),
      Offset(
        size.width * (.5 + math.sin(-t) * .1),
        size.height * (.5 + math.cos(-t) * .1),
      ),
    ];
    for (var i = 0; i < colors.length; i++) {
      final radius = size.width * (i == 1 ? .55 : .45);
      final rect = Rect.fromCircle(center: centers[i], radius: radius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            colors[i].withValues(alpha: .28),
            colors[i].withValues(alpha: 0),
          ],
        ).createShader(rect);
      canvas.drawCircle(centers[i], radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) =>
      old.palette.background != palette.background ||
      old.palette.primary != palette.primary ||
      old.palette.secondary != palette.secondary ||
      old.palette.tertiary != palette.tertiary ||
      old.palette.static != palette.static;
}
