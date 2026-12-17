import 'dart:math';
import 'package:flutter/material.dart';
import '../../providers/theme_settings.dart';

class WeatherAnimations extends StatefulWidget {
  final int weatherCode;
  final bool isDay;
  final ZenithThemeColors theme;
  final bool enabled;
  final double windSpeed;
  final double temperature;
  final bool enable3d;
  final bool showWiper;
  final WiperSpeed wiperSpeed;
  final WiperFrequency wiperFreq;
  final double moonPhase;

  const WeatherAnimations({
    super.key,
    required this.weatherCode,
    required this.isDay,
    required this.theme,
    this.enabled = true,
    this.windSpeed = 0,
    this.temperature = 20,
    this.enable3d = false,
    this.showWiper = true,
    this.wiperSpeed = WiperSpeed.normal,
    this.wiperFreq = WiperFrequency.continuous1,
    this.moonPhase = 0.5,
  });

  @override
  State<WeatherAnimations> createState() => _WeatherAnimationsState();
}

class _WeatherAnimationsState extends State<WeatherAnimations>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _rainCtrl;
  late final AnimationController _snowCtrl;
  late final AnimationController _cloudCtrl;
  late final AnimationController _sunCtrl;
  late final AnimationController _lightningCtrl;
  late final AnimationController _fogCtrl;
  late final AnimationController _shimmerCtrl;
  late final AnimationController _windCtrl;
  late final AnimationController _wiperCtrl;
  late final AnimationController _markCtrl;
  late final List<_RainDrop> _drops;
  late final List<_SnowFlake> _flakes;
  late final List<_Cloud> _clouds;
  late final List<_FogWisp> _fogWisps;
  late final List<_LightningBolt> _bolts;
  late final List<_DustMote> _dustMotes;
  late final List<_WindParticle> _windParticles;
  late final List<_Puddle> _puddles;
  final List<_GroundMark> _groundMarks = [];
  final _rand = Random(42);

  // Keep the scene rich while avoiding hundreds of independently painted
  // particles on every frame. The background remains animated, but its
  // workload is small enough for mid-range phones and lower refresh rates.
  static const int _rainCount = 180;
  static const int _snowCount = 96;
  static const int _cloudCount = 9;
  static const int _fogCount = 16;
  static const int _boltCount = 3;
  static const int _dustCount = 18;
  static const int _windCount = 12;
  static const int _puddleCount = 5;

  static const Color _rainBlueLight = Color(0xFF90CAF9);
  static const Color _rainBlueDark = Color(0xFF1E88E5);

  static const double _markFadeDuration = 1.8;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _rainCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _snowCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 5));
    _cloudCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 60));
    _sunCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 20));
    _lightningCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 8));
    _fogCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 30));
    _shimmerCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 4));
    _windCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _wiperCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _markCtrl =
        AnimationController(vsync: this, duration: const Duration(seconds: 3));

    _drops = List.generate(_rainCount, (i) => _RainDrop.generate(i, _rand))
      ..sort((a, b) => a.layer.compareTo(b.layer));
    _flakes = List.generate(_snowCount, (i) => _SnowFlake.generate(i, _rand))
      ..sort((a, b) => a.layer.compareTo(b.layer));
    _clouds = List.generate(_cloudCount, (i) => _Cloud.generate(i, _rand))
      ..sort((a, b) => a.layer.compareTo(b.layer));
    _fogWisps = List.generate(_fogCount, (_) => _FogWisp.random(_rand));
    _bolts =
        List.generate(_boltCount, (i) => _LightningBolt.generate(i, _rand));
    _dustMotes = List.generate(_dustCount, (_) => _DustMote.random(_rand));
    _windParticles =
        List.generate(_windCount, (_) => _WindParticle.random(_rand));
    _puddles = List.generate(_puddleCount, (_) => _Puddle.random(_rand));

    _updateActiveControllers();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopAllControllers();
    } else if (state == AppLifecycleState.resumed) {
      _updateActiveControllers();
    }
  }

  @override
  void didUpdateWidget(WeatherAnimations oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.weatherCode != widget.weatherCode ||
        oldWidget.isDay != widget.isDay ||
        oldWidget.windSpeed != widget.windSpeed ||
        oldWidget.temperature != widget.temperature ||
        oldWidget.enable3d != widget.enable3d ||
        oldWidget.showWiper != widget.showWiper ||
        oldWidget.wiperFreq != widget.wiperFreq) {
      _updateActiveControllers();
    }
  }

  void _stopAllControllers() {
    _rainCtrl.stop();
    _snowCtrl.stop();
    _cloudCtrl.stop();
    _sunCtrl.stop();
    _lightningCtrl.stop();
    _fogCtrl.stop();
    _shimmerCtrl.stop();
    _windCtrl.stop();
    _wiperCtrl.stop();
    _markCtrl.stop();
  }

  void _updateActiveControllers() {
    if (!widget.enabled || widget.theme.isNothing) {
      _stopAllControllers();
      return;
    }

    final scene = _scene;
    final isRainy = _isRainy;
    final isSnowy = scene == 'snow';
    final isWindy = _isWindy;
    final isHot = _isHot;

    _syncController(_rainCtrl, isRainy);
    _syncController(_snowCtrl, isSnowy);
    _syncController(_cloudCtrl, scene == 'cloudy' || scene == 'overcast');
    _syncController(
        _sunCtrl,
        scene == 'sunny' ||
            (widget.isDay && scene != 'rain' && scene != 'storm'));
    _syncController(_lightningCtrl, scene == 'storm');
    _syncController(_fogCtrl, scene == 'fog');
    _syncController(_shimmerCtrl, isHot);
    _syncController(_windCtrl, isWindy);
    _syncController(_markCtrl, isRainy);

    final showWiperActive = widget.enable3d &&
        widget.showWiper &&
        widget.wiperFreq != WiperFrequency.off &&
        (isRainy || isSnowy);
    if (showWiperActive) {
      if (!_wiperCtrl.isAnimating) {
        _wiperCtrl.repeat(reverse: true);
      }
    } else {
      _wiperCtrl.stop();
    }
  }

  void _syncController(AnimationController ctrl, bool active) {
    if (active) {
      if (!ctrl.isAnimating) ctrl.repeat();
    } else {
      if (ctrl.isAnimating) ctrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rainCtrl.dispose();
    _snowCtrl.dispose();
    _cloudCtrl.dispose();
    _sunCtrl.dispose();
    _lightningCtrl.dispose();
    _fogCtrl.dispose();
    _shimmerCtrl.dispose();
    _windCtrl.dispose();
    _wiperCtrl.dispose();
    _markCtrl.dispose();
    super.dispose();
  }

  String get _scene {
    if (widget.weatherCode == 0) return widget.isDay ? 'sunny' : 'stars';
    if (widget.weatherCode >= 1 && widget.weatherCode <= 3) return 'cloudy';
    if (widget.weatherCode >= 45 && widget.weatherCode <= 48) return 'fog';
    if ((widget.weatherCode >= 51 && widget.weatherCode <= 67) ||
        (widget.weatherCode >= 80 && widget.weatherCode <= 82)) {
      return 'rain';
    }
    if ((widget.weatherCode >= 71 && widget.weatherCode <= 77) ||
        (widget.weatherCode >= 85 && widget.weatherCode <= 86)) {
      return 'snow';
    }
    if (widget.weatherCode >= 95) return 'storm';
    return 'sunny';
  }

  bool get _isRainy => _scene == 'rain' || _scene == 'storm';
  bool get _isWindy => widget.windSpeed > 20;
  bool get _isHot => widget.temperature > 32;

  void _addGroundMark(double x, double y, double size) {
    _groundMarks.add(_GroundMark(x, y, size, _markCtrl.value));
    if (_groundMarks.length > 60) {
      _groundMarks.removeAt(0);
    }
  }

  List<AnimationController> get _activeControllers {
    final list = <AnimationController>[];
    if (_rainCtrl.isAnimating) list.add(_rainCtrl);
    if (_snowCtrl.isAnimating) list.add(_snowCtrl);
    if (_cloudCtrl.isAnimating) list.add(_cloudCtrl);
    if (_sunCtrl.isAnimating) list.add(_sunCtrl);
    if (_lightningCtrl.isAnimating) list.add(_lightningCtrl);
    if (_fogCtrl.isAnimating) list.add(_fogCtrl);
    if (_shimmerCtrl.isAnimating) list.add(_shimmerCtrl);
    if (_windCtrl.isAnimating) list.add(_windCtrl);
    if (_wiperCtrl.isAnimating) list.add(_wiperCtrl);
    if (_markCtrl.isAnimating) list.add(_markCtrl);
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    if (widget.theme.isNothing) return const SizedBox.shrink();

    final actives = _activeControllers;
    final animationListenable = actives.isNotEmpty
        ? Listenable.merge(actives)
        : _cloudCtrl; // fallback listenable when static

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animationListenable,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _WeatherAnimPainter(
            scene: _scene,
            rainT: _rainCtrl.value,
            snowT: _snowCtrl.value,
            cloudT: _cloudCtrl.value,
            sunT: _sunCtrl.value,
            lightningT: _lightningCtrl.value,
            fogT: _fogCtrl.value,
            shimmerT: _shimmerCtrl.value,
            windT: _windCtrl.value,
            wiperT: _wiperCtrl.value,
            markT: _markCtrl.value,
            isDay: widget.isDay,
            isRainy: _isRainy,
            isSnowy: _scene == 'snow',
            isWindy: _isWindy,
            isHot: _isHot,
            windSpeed: widget.windSpeed,
            enable3d: widget.enable3d,
            showWiper: widget.showWiper,
            wiperSpeed: widget.wiperSpeed,
            wiperFreq: widget.wiperFreq,
            drops: _drops,
            flakes: _flakes,
            clouds: _clouds,
            fogWisps: _fogWisps,
            bolts: _bolts,
            dustMotes: _dustMotes,
            windParticles: _windParticles,
            puddles: _puddles,
            groundMarks: _groundMarks,
            onMarkCreate: _addGroundMark,
            theme: widget.theme,
            rand: _rand,
            moonPhase: widget.moonPhase,
          ),
        ),
      ),
    );
  }
}

// --- Mark & Wiper classes ---

class _GroundMark {
  final double x;
  final double y;
  final double size;
  final double createdAt;
  _GroundMark(this.x, this.y, this.size, this.createdAt);
}

class _WiperDef {
  final double pivotXFrac;
  final double pivotYFrac;
  final double armLengthFrac;
  final double bladeLengthFrac;
  final double minAngle;
  final double maxAngle;

  const _WiperDef({
    required this.pivotXFrac,
    required this.pivotYFrac,
    required this.armLengthFrac,
    required this.bladeLengthFrac,
    required this.minAngle,
    required this.maxAngle,
  });

  double angleAt(double t) {
    final sweep = -cos(t * pi);
    final mid = (minAngle + maxAngle) / 2;
    final amp = (maxAngle - minAngle) / 2;
    return mid + amp * sweep;
  }

  double effectiveT(double rawT, WiperSpeed speed, WiperFrequency freq) {
    if (freq == WiperFrequency.off) return 0.25;

    final speedMul = switch (speed) {
      WiperSpeed.slow => 0.6,
      WiperSpeed.normal => 1.0,
      WiperSpeed.fast => 1.6,
    };

    final effective = rawT * speedMul;
    if (freq == WiperFrequency.intermittent) {
      final cyclePos = effective % 2.0;
      if (cyclePos > 0.35) return 0.25;
      return (cyclePos / 0.35).clamp(0.0, 1.0);
    }
    return effective % 1.0;
  }

  double clearedAngle(
      double t, double lag, WiperSpeed speed, WiperFrequency freq) {
    final et = effectiveT(t - lag, speed, freq);
    return angleAt(et);
  }
}

const _wipers = [
  _WiperDef(
    pivotXFrac: 0.5,
    pivotYFrac: 0.025,
    armLengthFrac: 0.33,
    bladeLengthFrac: 0.132,
    minAngle: pi / 6,
    maxAngle: 5 * pi / 6,
  ),
];

// --- Particle classes ---

class _RainDrop {
  final double xFrac;
  final double yStartFrac;
  final double length;
  final double thickness;
  final double fallSpeed;
  final double alpha;
  final double windTilt;
  final int layer; // 0 = Far Drizzle, 1 = Mid Rain, 2 = Foreground Heavy

  _RainDrop(
    this.xFrac,
    this.yStartFrac,
    this.length,
    this.thickness,
    this.fallSpeed,
    this.alpha,
    this.windTilt,
    this.layer,
  );

  factory _RainDrop.generate(int index, Random r) {
    final layer = index % 3; // 0: Far Drizzle, 1: Mid Rain, 2: Near Calm Streak
    final length = layer == 0
        ? (6.0 + r.nextDouble() * 8.0)
        : layer == 1
            ? (12.0 + r.nextDouble() * 10.0)
            : (18.0 + r.nextDouble() * 12.0);

    final thickness = layer == 0
        ? (0.5 + r.nextDouble() * 0.3)
        : layer == 1
            ? (0.8 + r.nextDouble() * 0.4)
            : (1.2 + r.nextDouble() * 0.4);

    final fallSpeed = layer == 0
        ? (0.25 + r.nextDouble() * 0.20)
        : layer == 1
            ? (0.45 + r.nextDouble() * 0.30)
            : (0.70 + r.nextDouble() * 0.35);

    final alpha = layer == 0
        ? 0.45
        : layer == 1
            ? 0.70
            : 0.90;

    return _RainDrop(
      r.nextDouble(),
      r.nextDouble(),
      length,
      thickness,
      fallSpeed,
      alpha,
      -0.08 + r.nextDouble() * 0.16,
      layer,
    );
  }
}

class _SnowFlake {
  final double xFrac;
  final double yStartFrac;
  final double radius;
  final double fallSpeed;
  final double driftPhase;
  final double alpha;
  final double driftAmplitude;
  final double rotation;
  final double rotSpeed;
  final bool isCrystal;
  final int
      layer; // 0 = Far Mote, 1 = Mid Flake, 2 = Foreground Crystalline Star

  _SnowFlake(
    this.xFrac,
    this.yStartFrac,
    this.radius,
    this.fallSpeed,
    this.driftPhase,
    this.alpha,
    this.driftAmplitude,
    this.rotation,
    this.rotSpeed,
    this.isCrystal,
    this.layer,
  );

  factory _SnowFlake.generate(int index, Random r) {
    final layer = index % 3; // 0: Far, 1: Mid, 2: Near
    final radius = layer == 0
        ? (1.0 + r.nextDouble() * 1.4)
        : layer == 1
            ? (2.4 + r.nextDouble() * 2.2)
            : (5.0 + r.nextDouble() * 3.5);

    final fallSpeed = layer == 0
        ? (0.05 + r.nextDouble() * 0.08)
        : layer == 1
            ? (0.12 + r.nextDouble() * 0.16)
            : (0.24 + r.nextDouble() * 0.28);

    final alpha = layer == 0
        ? 0.45
        : layer == 1
            ? 0.75
            : 0.95;
    final isCrystal = layer > 0 && r.nextDouble() > 0.35;

    return _SnowFlake(
      r.nextDouble(),
      r.nextDouble(),
      radius,
      fallSpeed,
      r.nextDouble() * pi * 2,
      alpha,
      6.0 + r.nextDouble() * 32.0,
      r.nextDouble() * pi * 2,
      -0.5 + r.nextDouble() * 1.0,
      isCrystal,
      layer,
    );
  }
}

class _Cloud {
  final double xStartFrac;
  final double yFrac;
  final double speed;
  final double scale;
  final double opacity;
  final double puffiness;
  final int seed;
  final int layer; // 0 = Far, 1 = Mid, 2 = Near

  _Cloud(
    this.xStartFrac,
    this.yFrac,
    this.speed,
    this.scale,
    this.opacity,
    this.puffiness,
    this.seed,
    this.layer,
  );

  factory _Cloud.generate(int index, Random r) {
    final layer = index % 3; // 0: Far, 1: Mid, 2: Near
    final scale = layer == 0
        ? (0.55 + r.nextDouble() * 0.25)
        : layer == 1
            ? (0.85 + r.nextDouble() * 0.35)
            : (1.25 + r.nextDouble() * 0.55);

    final speed = layer == 0
        ? (0.004 + r.nextDouble() * 0.006)
        : layer == 1
            ? (0.010 + r.nextDouble() * 0.012)
            : (0.018 + r.nextDouble() * 0.018);

    final yFrac = layer == 0
        ? (0.02 + r.nextDouble() * 0.10)
        : layer == 1
            ? (0.06 + r.nextDouble() * 0.14)
            : (0.12 + r.nextDouble() * 0.18);

    final opacity = layer == 0
        ? 0.82
        : layer == 1
            ? 0.92
            : 0.98;

    return _Cloud(
      (index / 14.0) + (r.nextDouble() * 0.08 - 0.04),
      yFrac,
      speed,
      scale,
      opacity,
      0.6 + r.nextDouble() * 0.4,
      r.nextInt(10000),
      layer,
    );
  }
}

class _FogWisp {
  final double xFrac;
  final double yFrac;
  final double radius;
  final double speed;
  final double alpha;
  final double stretch;
  _FogWisp(this.xFrac, this.yFrac, this.radius, this.speed, this.alpha,
      this.stretch);
  factory _FogWisp.random(Random r) => _FogWisp(
        r.nextDouble(),
        0.03 + r.nextDouble() * 0.95,
        15 + r.nextDouble() * 90,
        0.001 + r.nextDouble() * 0.03,
        0.015 + r.nextDouble() * 0.14,
        0.8 + r.nextDouble() * 5.0,
      );
}

class _LightningBolt {
  final int seed;
  final double triggerPhase;
  final double xPos;
  final double lengthScale;
  final double intensity;
  final int
      boltType; // 0 = Cloud-to-Ground, 1 = Cloud-to-Cloud Sheet, 2 = Forked Tendril

  _LightningBolt(
    this.seed,
    this.triggerPhase,
    this.xPos,
    this.lengthScale,
    this.intensity,
    this.boltType,
  );

  factory _LightningBolt.generate(int index, Random r) => _LightningBolt(
        r.nextInt(10000),
        r.nextDouble(),
        0.10 + r.nextDouble() * 0.80,
        0.50 + r.nextDouble() * 0.45,
        0.65 + r.nextDouble() * 0.35,
        index % 3,
      );
}

class _DustMote {
  final double xFrac;
  final double yFrac;
  final double speed;
  final double alpha;
  final double radius;
  final double turbulence;
  _DustMote(this.xFrac, this.yFrac, this.radius, this.speed, this.alpha,
      this.turbulence);
  factory _DustMote.random(Random r) => _DustMote(
        r.nextDouble(),
        r.nextDouble(),
        0.004 + r.nextDouble() * 0.05,
        0.08 + r.nextDouble() * 0.5,
        0.05 + r.nextDouble() * 0.55,
        r.nextDouble() * 4,
      );
}

class _WindParticle {
  final double yFrac;
  final double speed;
  final double alpha;
  final double length;
  final double phase;
  _WindParticle(this.yFrac, this.speed, this.alpha, this.length, this.phase);
  factory _WindParticle.random(Random r) => _WindParticle(
        r.nextDouble(),
        0.4 + r.nextDouble() * 2.5,
        0.04 + r.nextDouble() * 0.2,
        15 + r.nextDouble() * 80,
        r.nextDouble() * pi * 2,
      );
}

class _Puddle {
  final double xFrac;
  final double yFrac;
  final double radius;
  final double alpha;
  final double ripplePhase;
  _Puddle(this.xFrac, this.yFrac, this.radius, this.alpha, this.ripplePhase);
  factory _Puddle.random(Random r) => _Puddle(
        0.03 + r.nextDouble() * 0.94,
        0.86 + r.nextDouble() * 0.12,
        8 + r.nextDouble() * 55,
        0.02 + r.nextDouble() * 0.09,
        r.nextDouble() * pi * 2,
      );
}

// --- Painter ---

class _WeatherAnimPainter extends CustomPainter {
  final String scene;
  final double rainT, snowT, cloudT, sunT, lightningT, fogT, shimmerT, windT;
  final double wiperT, markT;
  final bool isDay, isRainy, isSnowy, isWindy, isHot;
  final double windSpeed;
  final bool enable3d;
  final bool showWiper;
  final WiperSpeed wiperSpeed;
  final WiperFrequency wiperFreq;
  final List<_RainDrop> drops;
  final List<_SnowFlake> flakes;
  final List<_Cloud> clouds;
  final List<_FogWisp> fogWisps;
  final List<_LightningBolt> bolts;
  final List<_DustMote> dustMotes;
  final List<_WindParticle> windParticles;
  final List<_Puddle> puddles;
  final List<_GroundMark> groundMarks;
  final void Function(double x, double y, double size) onMarkCreate;
  final ZenithThemeColors theme;
  final Random rand;
  final double moonPhase;

  _WeatherAnimPainter({
    required this.scene,
    required this.rainT,
    required this.snowT,
    required this.cloudT,
    required this.sunT,
    required this.lightningT,
    required this.fogT,
    required this.shimmerT,
    required this.windT,
    required this.wiperT,
    required this.markT,
    required this.isDay,
    required this.isRainy,
    required this.isSnowy,
    required this.isWindy,
    required this.isHot,
    required this.windSpeed,
    required this.enable3d,
    required this.showWiper,
    required this.wiperSpeed,
    required this.wiperFreq,
    required this.drops,
    required this.flakes,
    required this.clouds,
    required this.fogWisps,
    required this.bolts,
    required this.dustMotes,
    required this.windParticles,
    required this.puddles,
    required this.groundMarks,
    required this.onMarkCreate,
    required this.theme,
    required this.rand,
    this.moonPhase = 0.5,
  });

  // Cached Paints
  final Paint _dropPaint = Paint()..strokeCap = StrokeCap.round;
  final Paint _cloudShadowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);
  final Paint _cloudBodyPaint = Paint();
  final Paint _cloudLobe1Paint = Paint();
  final Paint _cloudLobe2Paint = Paint();
  final Paint _cloudRimPaint = Paint();
  final Paint _snowGlowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
  final Paint _snowCorePaint = Paint();
  final Paint _snowArmPaint = Paint()..strokeCap = StrokeCap.round;
  final Paint _snowBranchPaint = Paint()..strokeCap = StrokeCap.round;
  final Paint _snowMotePaint = Paint();

  // Cached Randoms
  final Random _starRand = Random(12);
  final Random _snowRand = Random(15);

  bool get _isWiperActive =>
      enable3d &&
      showWiper &&
      (isRainy || isSnowy) &&
      wiperFreq != WiperFrequency.off;

  @override
  void paint(Canvas canvas, Size size) {
    if (scene == 'fog') _drawFogBase(canvas, size);

    if (isDay) _drawSunGlow(canvas, size);
    if (!isDay) _drawStars(canvas, size);

    if (scene == 'sunny' && isDay) _drawDustMotes(canvas, size);

    if (scene == 'cloudy' ||
        scene == 'rain' ||
        scene == 'snow' ||
        scene == 'storm' ||
        scene == 'fog') {
      _drawClouds(canvas, size);
    }

    if (isRainy) {
      _drawPuddles(canvas, size);
      _drawRain(canvas, size);
      if (!_isWiperActive) {
        _drawRainCurtain(canvas, size);
        _drawSplashes(canvas, size);
      }
      _drawGroundMarks(canvas, size);
      _drawMarks3D(canvas, size);
    }

    if (isSnowy) {
      _drawSnow(canvas, size);
    }

    if (scene == 'storm') _drawLightning(canvas, size);

    if (scene == 'fog') _drawFogWisps(canvas, size);

    if (isWindy) _drawWindLines(canvas, size);
    if (isHot && scene == 'sunny') _drawHeatShimmer(canvas, size);

    if (_isWiperActive) {
      _drawWiperClear(canvas, size);
      _drawWipers(canvas, size);
    }
  }

  // --- Ground Marks ---

  void _drawGroundMarks(Canvas canvas, Size size) {
    final toRemove = <int>[];
    for (int i = 0; i < groundMarks.length; i++) {
      final m = groundMarks[i];
      final age = ((markT - m.createdAt) % 1.0);
      if (age > _WeatherAnimationsState._markFadeDuration / 3.0) {
        toRemove.add(i);
        continue;
      }

      if (_isWiperActive && _isInWiperPath(m.x, m.y, size)) {
        toRemove.add(i);
        continue;
      }

      final life =
          1.0 - (age / (_WeatherAnimationsState._markFadeDuration / 3.0));
      final alpha = (life * life * 120).toInt().clamp(0, 120);

      final markPaint = Paint()
        ..color = _WeatherAnimationsState._rainBlueDark.withAlpha(alpha);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(m.x, m.y),
          width: m.size * (1.0 + age * 2),
          height: m.size * 0.4 * (1.0 + age),
        ),
        markPaint,
      );

      final rimPaint = Paint()
        ..color = _WeatherAnimationsState._rainBlueLight.withAlpha((alpha ~/ 3))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(m.x, m.y),
          width: m.size * (1.5 + age * 3),
          height: m.size * 0.5 * (1.0 + age * 1.5),
        ),
        rimPaint,
      );
    }
    for (final i in toRemove.reversed) {
      if (i < groundMarks.length) groundMarks.removeAt(i);
    }
  }

  void _drawMarks3D(Canvas canvas, Size size) {
    if (!enable3d || !isRainy) return;
    final vpX = size.width / 2;
    final vpY = -size.height * 0.3;

    for (final d in drops) {
      if (d.layer != 0 && rand.nextDouble() > 0.15) continue;
      final t = rainT * d.fallSpeed;
      final rawY = ((d.yStartFrac + t) % 1.0);
      if (rawY < 0.92) continue;
      final persp = 0.3 + 0.7 * rawY;
      final xBase = d.xFrac * size.width;
      final interpX = vpX + (xBase - vpX) * persp;
      final interpY = vpY + ((rawY * size.height) - vpY) * persp;

      if (_isWiperActive && _isInWiperPath(interpX, interpY, size)) continue;

      onMarkCreate(interpX, interpY, 2.0 + rand.nextDouble() * 3.0);
    }
  }

  void _drawWiperClear(Canvas canvas, Size size) {
    for (final wiper in _wipers) {
      final t = wiper.effectiveT(wiperT, wiperSpeed, wiperFreq);
      final angle = wiper.angleAt(t);
      final lagT = wiper.effectiveT(wiperT - 0.06, wiperSpeed, wiperFreq);
      final lagAngle = wiper.angleAt(lagT);
      final pivotX = wiper.pivotXFrac * size.width;
      final pivotY = wiper.pivotYFrac * size.height;
      final totalLen =
          (wiper.armLengthFrac + wiper.bladeLengthFrac) * size.height;
      final r = totalLen * 1.15;

      final path = Path();
      path.moveTo(pivotX, pivotY);
      final sweepStart = min(lagAngle, angle);
      final sweepEnd = max(lagAngle, angle);
      path.arcTo(
        Rect.fromCircle(center: Offset(pivotX, pivotY), radius: r),
        sweepStart,
        sweepEnd - sweepStart,
        true,
      );
      path.close();

      final clearPaint = Paint()
        ..shader = SweepGradient(
          center: Alignment(
            (pivotX / size.width) * 2 - 1,
            (pivotY / size.height) * 2 - 1,
          ),
          startAngle: sweepStart,
          endAngle: sweepEnd,
          colors: [
            Colors.white.withAlpha(55),
            Colors.white.withAlpha(30),
            Colors.white.withAlpha(8),
            Colors.transparent,
          ],
          stops: const [0.0, 0.35, 0.7, 1.0],
        ).createShader(
            Rect.fromCircle(center: Offset(pivotX, pivotY), radius: r));
      canvas.drawPath(path, clearPaint);

      final streakPaint = Paint()
        ..color = _WeatherAnimationsState._rainBlueLight.withAlpha(10)
        ..strokeWidth = 2.5 + sin(t * pi * 4) * 0.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(pivotX + wiper.armLengthFrac * size.height * cos(angle),
            pivotY + wiper.armLengthFrac * size.height * sin(angle)),
        Offset(pivotX + totalLen * cos(angle), pivotY + totalLen * sin(angle)),
        streakPaint,
      );
    }
  }

  void _drawWipers(Canvas canvas, Size size) {
    for (final wiper in _wipers) {
      final t = wiper.effectiveT(wiperT, wiperSpeed, wiperFreq);
      final angle = wiper.angleAt(t);
      if (wiperFreq == WiperFrequency.off) return;
      final pivotX = wiper.pivotXFrac * size.width;
      final pivotY = wiper.pivotYFrac * size.height;
      final armLen = wiper.armLengthFrac * size.height;
      final bladeLen = wiper.bladeLengthFrac * size.height;
      final armEndX = pivotX + armLen * cos(angle);
      final armEndY = pivotY + armLen * sin(angle);
      final tipX = pivotX + (armLen + bladeLen) * cos(angle);
      final tipY = pivotY + (armLen + bladeLen) * sin(angle);
      final perpAngle = angle + pi / 2;

      final notchPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1A1A2E), Color(0xFF0D0D1A), Colors.black],
          stops: [0.0, 0.5, 1.0],
        ).createShader(
            Rect.fromCircle(center: Offset(pivotX, pivotY), radius: 12));
      canvas.drawCircle(Offset(pivotX, pivotY), 12, notchPaint);
      final notchRim = Paint()
        ..color = const Color(0xFF333355)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(Offset(pivotX, pivotY), 12, notchRim);

      final lensHi = Paint()..color = Colors.white.withAlpha(25);
      canvas.drawCircle(Offset(pivotX - 3, pivotY - 3), 4, lensHi);
      final lensDot = Paint()..color = const Color(0xFF1A237E).withAlpha(100);
      canvas.drawCircle(Offset(pivotX + 2, pivotY + 1), 2, lensDot);

      final armShadow = Paint()
        ..color = Colors.black.withAlpha(50)
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(pivotX + 1, pivotY + 1),
          Offset(armEndX + 1, armEndY + 1), armShadow);

      final armPaint = Paint()
        ..color = const Color(0xFF2A2A2A)
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(pivotX, pivotY), Offset(armEndX, armEndY), armPaint);

      final armHighlight = Paint()
        ..color = const Color(0xFF555555)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(pivotX + 0.5, pivotY - 0.5),
          Offset(armEndX + 0.5, armEndY - 0.5), armHighlight);

      final jointPaint = Paint()..color = const Color(0xFF222222);
      canvas.drawCircle(Offset(pivotX, pivotY), 5, jointPaint);
      final jointRim = Paint()
        ..color = const Color(0xFF555577)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(Offset(pivotX, pivotY), 5, jointRim);

      final holderPaint = Paint()
        ..color = const Color(0xFF383838)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(armEndX, armEndY), Offset(tipX, tipY), holderPaint);

      final bladePaint = Paint()
        ..color = const Color(0xFF1E1E1E)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(armEndX, armEndY), Offset(tipX, tipY), bladePaint);

      final rubberHi = Paint()
        ..color = Colors.white.withAlpha(12)
        ..strokeWidth = 0.6;
      canvas.drawLine(Offset(armEndX + 0.5, armEndY - 0.5),
          Offset(tipX + 0.5, tipY - 0.5), rubberHi);

      final waterLine = Paint()
        ..color = _WeatherAnimationsState._rainBlueLight.withAlpha(30)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(armEndX - cos(perpAngle) * 5, armEndY - sin(perpAngle) * 5),
          Offset(tipX - cos(perpAngle) * 1, tipY - sin(perpAngle) * 1),
          waterLine);

      final dropPaint = Paint()
        ..color = _WeatherAnimationsState._rainBlueLight.withAlpha(35);
      for (int i = 0; i < 5; i++) {
        final frac = 0.15 + i * 0.18;
        final dx = armEndX + (tipX - armEndX) * frac;
        final dy = armEndY + (tipY - armEndY) * frac;
        canvas.drawCircle(
            Offset(dx + cos(perpAngle) * 3.5, dy + sin(perpAngle) * 3.5),
            0.8 + sin(wiperT * pi * 5 + i * 1.5) * 0.4,
            dropPaint);
      }
    }
  }

  bool _isInWiperPath(double x, double y, Size size) {
    for (final wiper in _wipers) {
      final t = wiper.effectiveT(wiperT, wiperSpeed, wiperFreq);
      final angle = wiper.angleAt(t);
      final pivotX = wiper.pivotXFrac * size.width;
      final pivotY = wiper.pivotYFrac * size.height;
      final totalLen =
          (wiper.armLengthFrac + wiper.bladeLengthFrac) * size.height;

      final dx = x - pivotX;
      final dy = y - pivotY;
      final dist = sqrt(dx * dx + dy * dy);
      if (dist > totalLen * 1.2 || dist < totalLen * 0.12) continue;

      final pointAngle = atan2(dy, dx);
      var angleDiff = (pointAngle - angle);
      while (angleDiff > pi) {
        angleDiff -= 2 * pi;
      }
      while (angleDiff < -pi) {
        angleDiff += 2 * pi;
      }

      if (angleDiff.abs() < 0.28 && dist > totalLen * 0.15) return true;
    }
    return false;
  }

  // --- 2D Rain (Ground-Up Hyper-Realistic Physics Engine) ---

  void _drawRain(Canvas canvas, Size size) {
    final windOff = windSpeed.clamp(0, 60) * 0.08;

    for (final d in drops) {
      final yPos = ((d.yStartFrac + rainT * d.fallSpeed) % 1.0) * size.height;
      final xPos =
          d.xFrac * size.width + sin(rainT * pi * 6 + d.xFrac * 40) * 2.0;

      if (_isWiperActive && _isInWiperPath(xPos, yPos, size)) {
        if (yPos + d.length >= size.height * 0.94 && rand.nextDouble() < 0.15) {
          onMarkCreate(xPos, size.height * 0.95, 2.0 + rand.nextDouble() * 4.0);
        }
        continue;
      }

      final slantX = xPos - (d.length * 0.18) + (d.windTilt * windOff * 25);
      final endY = yPos + d.length;

      // Color & Opacity styling per depth layer
      late Color coreColor, blurColor;
      if (d.layer == 0) {
        // Far Ambient Drizzle
        coreColor = const Color(0xFF90CAF9).withValues(alpha: d.alpha * 0.45);
        blurColor = const Color(0xFF64B5F6).withValues(alpha: d.alpha * 0.20);
      } else if (d.layer == 1) {
        // Midground Velocity Rain
        coreColor = const Color(0xFFE3F2FD).withValues(alpha: d.alpha * 0.75);
        blurColor = const Color(0xFF90CAF9).withValues(alpha: d.alpha * 0.35);
      } else {
        // Foreground Heavy Streak
        coreColor = const Color(0xFFFFFFFF).withValues(alpha: d.alpha * 0.95);
        blurColor = const Color(0xFFBBDEFB).withValues(alpha: d.alpha * 0.50);
      }

      // PASS 1: Translucent Motion Blur Trail
      _dropPaint
        ..strokeWidth = d.thickness * 1.6
        ..color = blurColor;
      canvas.drawLine(Offset(xPos, yPos), Offset(slantX, endY), _dropPaint);

      // PASS 2: High-Contrast Specular Water Drop Line
      _dropPaint
        ..strokeWidth = d.thickness
        ..color = coreColor;
      canvas.drawLine(Offset(xPos, yPos), Offset(slantX, endY), _dropPaint);

      // PASS 3: Specular Glint Highlight on Foreground Heavy Drops
      if (d.layer == 2 && d.thickness > 2.0) {
        _dropPaint
          ..strokeWidth = d.thickness * 0.4
          ..color = Colors.white;
        canvas.drawLine(
          Offset(xPos - 0.5, yPos + d.length * 0.2),
          Offset(slantX - 0.5, endY - d.length * 0.2),
          _dropPaint,
        );
      }

      // Ground Impact Trigger
      if (yPos + d.length >= size.height * 0.92 && rand.nextDouble() < 0.10) {
        onMarkCreate(xPos, size.height * 0.94, 2.0 + rand.nextDouble() * 4.0);
      }
    }
  }

  void _drawRainCurtain(Canvas canvas, Size size) {
    final curtain = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF90CAF9).withValues(alpha: 0.03),
          const Color(0xFF42A5F5).withValues(alpha: 0.12),
          const Color(0xFF1E88E5).withValues(alpha: 0.05),
          Colors.transparent,
        ],
        stops: const [0.0, 0.40, 0.85, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, curtain);
  }

  void _drawSplashes(Canvas canvas, Size size) {
    for (int i = 0; i < 28; i++) {
      final sx = size.width *
          (0.02 + i * 0.035 + sin(rainT * pi * 4 + i * 1.7) * 0.03);
      final sy = size.height * (0.91 + sin(rainT * pi * 3 + i * 2.3) * 0.04);
      final phase = (rainT * 5 + i * 0.6) % 1.0;
      final splashRadius = 1.5 + phase * 9.0;

      // 1. Expanding Ground Impact Ripple Ring
      final ringPaint = Paint()
        ..color = const Color(0xFF90CAF9)
            .withValues(alpha: (0.45 * (1.0 - phase)).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(sx, sy),
            width: splashRadius * 2.4,
            height: splashRadius * 0.8),
        ringPaint,
      );

      // 2. Upward Micro-Droplet Trajectories
      if (phase < 0.65) {
        final dropletPaint = Paint()
          ..color = const Color(0xFFE3F2FD)
              .withValues(alpha: (0.75 * (1.0 - phase * 1.4)).clamp(0.0, 1.0));

        for (int j = 0; j < 4; j++) {
          final angle = -pi / 6 - (j * pi / 4) + sin(phase * pi) * 0.2;
          final dist = splashRadius * (1.2 + j * 0.3);
          final dx = sx + cos(angle) * dist;
          final dy = sy + sin(angle) * dist * 0.6 - (1.0 - phase) * 6.0;
          canvas.drawCircle(
              Offset(dx, dy), 0.8 + (1.0 - phase) * 0.6, dropletPaint);
        }
      }
    }
  }

  void _drawPuddles(Canvas canvas, Size size) {
    for (final p in puddles) {
      final ripple = sin(rainT * pi * 4 + p.ripplePhase) * 0.18 + 1.0;
      final centerOffset = Offset(p.xFrac * size.width, p.yFrac * size.height);

      // Puddle Body Base
      final paint = Paint()
        ..color = const Color(0xFF1565C0)
            .withValues(alpha: (p.alpha * 0.35).clamp(0.0, 1.0));
      canvas.drawOval(
        Rect.fromCenter(
          center: centerOffset,
          width: p.radius * 2.2 * ripple,
          height: p.radius * 0.7 * ripple,
        ),
        paint,
      );

      // Specular Rim Reflection
      final hi = Paint()
        ..color = const Color(0xFFBBDEFB)
            .withValues(alpha: (p.alpha * 0.50).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      canvas.drawOval(
        Rect.fromCenter(
          center: centerOffset,
          width: p.radius * 1.8 * ripple,
          height: p.radius * 0.55 * ripple,
        ),
        hi,
      );
    }
  }

  // --- Sun, Stars & Clouds ---

  void _drawSunGlow(Canvas canvas, Size size) {
    if (!isDay) return;
    final cx = size.width * 0.82;
    final cy = size.height * 0.14;

    // 1. Massive Solar Atmosphere Corona Glow
    final outerCorona = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFF59D).withValues(alpha: 0.35),
          const Color(0xFFFFB74D).withValues(alpha: 0.18),
          const Color(0xFFFF8F00).withValues(alpha: 0.05),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 0.75, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: size.width * 0.48));
    canvas.drawCircle(Offset(cx, cy), size.width * 0.48, outerCorona);

    // 2. Mid Solar Aura Ring
    final midAura = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFFDE7).withValues(alpha: 0.8),
          const Color(0xFFFFF176).withValues(alpha: 0.45),
          const Color(0xFFFF9800).withValues(alpha: 0.1),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 0.8, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: size.width * 0.22));
    canvas.drawCircle(Offset(cx, cy), size.width * 0.22, midAura);

    // 3. Central Solar Core Disc
    final coreGlow = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFFFF59D),
          Color(0xFFFFD54F),
        ],
        stops: [0.0, 0.6, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: size.width * 0.09));
    canvas.drawCircle(Offset(cx, cy), size.width * 0.09, coreGlow);

    // 4. Rotating Solar Rays
    for (int i = 0; i < 12; i++) {
      final a = (i / 12) * pi * 2 + sunT * 0.4;
      final rayLen = size.width * (0.16 + 0.05 * sin(sunT * pi * 4 + i * 1.5));
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(a);
      final rayPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFFFFFDE7).withValues(alpha: 0.6),
            const Color(0xFFFFB74D).withValues(alpha: 0.2),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(size.width * 0.08, -2, rayLen, 4));
      canvas.drawRect(
          Rect.fromLTWH(size.width * 0.08, -2, rayLen, 4), rayPaint);
      canvas.restore();
    }
  }

  void _drawStars(Canvas canvas, Size size) {
    final r = _starRand;

    for (int i = 0; i < 260; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height * 0.85;
      final brightness = 0.35 + r.nextDouble() * 0.65;
      final starSeed = i * 1.7;

      // Multi-speed dynamic breathing & twinkling oscillation
      final speedMult = (i % 3 == 0)
          ? 0.6
          : (i % 3 == 1)
              ? 1.4
              : 2.2;
      final breathe = (sin(sunT * pi * speedMult + starSeed) + 1.0) / 2.0;

      final starColor = i % 7 == 0
          ? const Color(0xFF81D4FA) // Blue-white giant
          : i % 11 == 0
              ? const Color(0xFFFFE082) // Amber star
              : Colors.white;

      final baseRadius = 0.6 + brightness * 1.4;
      final coreAlpha = (80 + 175 * breathe * brightness).toInt().clamp(0, 255);

      // Smooth Breathing Glow Aura (concentric alpha rings for zero GPU blur stalls)
      if (breathe > 0.02) {
        final glowRadius = baseRadius * (1.6 + breathe * 4.2);
        final glowAlpha =
            (coreAlpha * (0.25 + breathe * 0.45)).toInt().clamp(0, 255);

        canvas.drawCircle(Offset(x, y), glowRadius * 1.3,
            Paint()..color = starColor.withAlpha(glowAlpha ~/ 4));
        canvas.drawCircle(Offset(x, y), glowRadius * 0.75,
            Paint()..color = starColor.withAlpha(glowAlpha ~/ 2));
      }

      // Core Star Disc (Permanent fixed position, breathing intensity)
      final corePaint = Paint()..color = starColor.withAlpha(coreAlpha);
      canvas.drawCircle(Offset(x, y), baseRadius, corePaint);

      // Occasional Specular Star-Flare Rays on peak breath pulses for large stars
      if (baseRadius > 1.4 && breathe > 0.70) {
        final flareAlpha =
            ((breathe - 0.70) / 0.30 * 160).toInt().clamp(0, 255);
        final flarePaint = Paint()
          ..color = starColor.withAlpha(flareAlpha)
          ..strokeWidth = 0.8
          ..strokeCap = StrokeCap.round;

        final rayLen = baseRadius * (2.5 + breathe * 3.0);
        canvas.drawLine(
            Offset(x - rayLen, y), Offset(x + rayLen, y), flarePaint);
        canvas.drawLine(
            Offset(x, y - rayLen), Offset(x, y + rayLen), flarePaint);
      }
    }

    if (!isDay && !enable3d) {
      _drawMoon(canvas, size);
    }
  }

  void _drawMoon(Canvas canvas, Size size) {
    final mx = size.width * 0.82;
    final my = size.height * 0.14;
    final radius = size.width * 0.088;

    // PASS 1: Massive Celestial Atmosphere Bloom Corona
    final lunarGlow = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x73E0F7FA),
          Color(0x3880DEEA),
          Color(0x140284C7),
          Colors.transparent,
        ],
        stops: [0.0, 0.40, 0.75, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset(mx, my), radius: size.width * 0.42));
    canvas.drawCircle(Offset(mx, my), size.width * 0.42, lunarGlow);

    // PASS 2: Inner Specular Lunar Atmosphere Ring
    final innerAura = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xD9F8FAFC),
          Color(0x73E2E8F0),
          Colors.transparent,
        ],
        stops: [0.0, 0.65, 1.0],
      ).createShader(
          Rect.fromCircle(center: Offset(mx, my), radius: radius * 1.65));
    canvas.drawCircle(Offset(mx, my), radius * 1.65, innerAura);

    // PASS 3: Radiant Photorealistic Full Moon Orb
    final moonBody = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.30, -0.30),
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFF1F5F9),
          Color(0xFFE2E8F0),
          Color(0xFFCBD5E1),
        ],
        stops: [0.0, 0.40, 0.75, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(mx, my), radius: radius));
    canvas.drawCircle(Offset(mx, my), radius, moonBody);

    // PASS 4: Organic Lunar Mare Basins & Craters (Full Moon Detail)
    final marePaint = Paint()
      ..color = const Color(0xFF64748B).withValues(alpha: 0.48);

    // Sea of Tranquility & Serenity
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(mx - radius * 0.28, my - radius * 0.22),
          width: radius * 0.65,
          height: radius * 0.50),
      marePaint,
    );
    // Ocean of Storms
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(mx + radius * 0.32, my + radius * 0.18),
          width: radius * 0.75,
          height: radius * 0.55),
      marePaint,
    );
    // Sea of Crises & Nectar
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(mx - radius * 0.15, my + radius * 0.35),
          width: radius * 0.45,
          height: radius * 0.35),
      marePaint,
    );

    // Tycho & Copernicus Impact Ray Craters
    final tychoCenter = Offset(mx + radius * 0.22, my - radius * 0.28);
    final tychoPaint = Paint()..color = Colors.white.withValues(alpha: 0.90);
    canvas.drawCircle(tychoCenter, radius * 0.08, tychoPaint);

    // Tycho Ray Streaks radiating outward across the Full Moon
    final rayPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 0.9;
    for (int r = 0; r < 8; r++) {
      final rayAngle = (r / 8) * pi * 2;
      canvas.drawLine(
        tychoCenter,
        Offset(tychoCenter.dx + cos(rayAngle) * radius * 0.65,
            tychoCenter.dy + sin(rayAngle) * radius * 0.65),
        rayPaint,
      );
    }

    // Specular Full Moon Outer Edge Rim Highlight
    final rimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(Offset(mx, my), radius, rimPaint);
  }

  void _drawDustMotes(Canvas canvas, Size size) {
    for (final m in dustMotes) {
      final y = ((m.yFrac + sunT * m.speed) % 1.0) * size.height;
      final turb = sin(sunT * pi * 3 + m.xFrac * 20) * m.turbulence;
      final x = (m.xFrac * size.width) + turb;
      final glow = Paint()
        ..color = Colors.white.withAlpha((m.alpha * 30).toInt());
      canvas.drawCircle(Offset(x, y), m.radius + 2, glow);
      final body = Paint()
        ..color = Colors.white.withAlpha((m.alpha * 200).toInt());
      canvas.drawCircle(Offset(x, y), m.radius, body);
    }
  }

  void _drawClouds(Canvas canvas, Size size) {
    final isRainyOrStorm = isRainy || scene == 'storm' || scene == 'overcast';
    final isNightSky = !isDay && !isRainyOrStorm;

    for (final c in clouds) {
      final raw = c.xStartFrac + cloudT * c.speed;
      final normalized = (raw % 1.6);
      final nn = normalized < 0 ? normalized + 1.6 : normalized;
      final cx = (size.width * nn) - size.width * 0.3;
      final cy = size.height * c.yFrac;

      // Refined smaller cloud scale
      final baseW = size.width * 0.42 * c.scale;
      final baseH = baseW * 0.38;

      // Organic breathing oscillation
      final pulse = sin(cloudT * pi * 2 + c.seed * 0.1) * c.puffiness * 5;
      final breatheScale = 1.0 + 0.02 * cos(cloudT * pi * 4 + c.seed);
      final w = baseW * breatheScale;
      final h = baseH * breatheScale;

      // Color Palette Definition for current weather state
      late Color bodyTop, bodyMid, bodyBottom, shadowColor, rimColor;

      if (isRainyOrStorm) {
        if (scene == 'storm') {
          bodyTop = const Color(0xFF334155);
          bodyMid = const Color(0xFF1E293B);
          bodyBottom = const Color(0xFF0F172A);
          shadowColor = const Color(0xFF020617);
          rimColor = const Color(0xFF94A3B8);
        } else {
          bodyTop = const Color(0xFF475569);
          bodyMid = const Color(0xFF334155);
          bodyBottom = const Color(0xFF1E293B);
          shadowColor = const Color(0xFF0F172A);
          rimColor = const Color(0xFFCBD5E1);
        }
      } else if (isNightSky) {
        bodyTop = const Color(0xFF475569);
        bodyMid = const Color(0xFF334155);
        bodyBottom = const Color(0xFF1E293B);
        shadowColor = const Color(0xFF0F172A);
        rimColor = const Color(0xFF94A3B8);
      } else {
        // Fair / Sunny Day
        bodyTop = const Color(0xFFFFFFFF);
        bodyMid = const Color(0xFFF8FAFC);
        bodyBottom = const Color(0xFFCBD5E1);
        shadowColor = const Color(0xFF94A3B8);
        rimColor = const Color(0xFFFFFFFF);
      }

      final celDx = cx - (size.width * 0.82);
      final celDy = cy - (size.height * 0.14);
      final celDist = sqrt(celDx * celDx + celDy * celDy);
      final celestialZoneRadius = size.width * 0.45;
      final isNearCelestial = celDist < celestialZoneRadius;

      double effOpacity = c.opacity;
      if (isNearCelestial && scene != 'storm') {
        // High translucency near Sun / Moon so celestial orb shines vividly through
        final softenFactor = (celDist / celestialZoneRadius).clamp(0.18, 1.0);
        effOpacity *= softenFactor;
      }

      // Helper to generate a multi-lobe organic path for this cloud instance
      Path buildCloudPath(double dx, double dy, double scaleMult) {
        final path = Path();
        final sw = w * scaleMult;
        final sh = h * scaleMult;

        // 9 overlapping volumetric puff lobes forming an organic cumulus dome
        path.addOval(Rect.fromCircle(
            center: Offset(cx + dx, cy + dy + pulse), radius: sh * 0.70));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.28 + dx, cy - sh * 0.16 + dy + pulse),
            radius: sh * 0.62));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.58 + dx, cy + dy + pulse),
            radius: sh * 0.65));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.14 + dx, cy + sh * 0.16 + dy + pulse),
            radius: sh * 0.50));
        path.addOval(Rect.fromCircle(
            center: Offset(cx - sw * 0.12 + dx, cy + sh * 0.08 + dy + pulse),
            radius: sh * 0.40));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.42 + dx, cy + sh * 0.18 + dy + pulse),
            radius: sh * 0.36));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.72 + dx, cy + sh * 0.10 + dy + pulse),
            radius: sh * 0.32));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.22 + dx, cy - sh * 0.26 + dy + pulse),
            radius: sh * 0.44));
        path.addOval(Rect.fromCircle(
            center: Offset(cx + sw * 0.48 + dx, cy - sh * 0.22 + dy + pulse),
            radius: sh * 0.40));

        return path;
      }

      // PASS 1: Underbelly Volumetric Occlusion Shadow (Soft blur, no stroke outlines)
      final shadowPath = buildCloudPath(6.0, 8.0, 1.02);
      _cloudShadowPaint.color =
          shadowColor.withValues(alpha: effOpacity * 0.50);
      canvas.drawPath(shadowPath, _cloudShadowPaint);

      // PASS 2: Main Cloud Body Gradient Fill
      final bodyPath = buildCloudPath(0.0, 0.0, 1.0);
      _cloudBodyPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          bodyTop.withValues(alpha: effOpacity * 0.98),
          bodyMid.withValues(alpha: effOpacity * 0.95),
          bodyBottom.withValues(alpha: effOpacity * 0.90),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(
          Rect.fromLTWH(cx - w * 0.2, cy - h * 0.4, w * 1.1, h * 1.6));
      canvas.drawPath(bodyPath, _cloudBodyPaint);

      // PASS 3: Individual Spherical Lobe Highlights (Internal 3D Bumps)
      _cloudLobe1Paint.shader = RadialGradient(
        colors: [
          rimColor.withValues(alpha: effOpacity * 0.55),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
          center: Offset(cx + w * 0.28, cy - h * 0.16 + pulse),
          radius: h * 0.62));
      canvas.drawCircle(Offset(cx + w * 0.28, cy - h * 0.16 + pulse), h * 0.62,
          _cloudLobe1Paint);

      _cloudLobe2Paint.shader = RadialGradient(
        colors: [
          rimColor.withValues(alpha: effOpacity * 0.45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
          center: Offset(cx + w * 0.48, cy - h * 0.22 + pulse),
          radius: h * 0.40));
      canvas.drawCircle(Offset(cx + w * 0.48, cy - h * 0.22 + pulse), h * 0.40,
          _cloudLobe2Paint);

      // PASS 4: Top Sun-Lit Specular Rim Path Highlight
      final rimPath = Path();
      rimPath.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.28, cy - h * 0.22 + pulse),
          radius: h * 0.30));
      rimPath.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.48, cy - h * 0.26 + pulse),
          radius: h * 0.25));

      _cloudRimPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          rimColor.withValues(alpha: effOpacity * 0.85),
          rimColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(cx, cy - h * 0.4, w * 0.8, h * 0.5));
      canvas.drawPath(rimPath, _cloudRimPaint);
    }
  }

  // --- 2D Snowing & Crystalline Physics (Ground-Up Engine) ---

  void _drawSnow(Canvas canvas, Size size) {
    for (final f in flakes) {
      final yPos = ((f.yStartFrac + snowT * f.fallSpeed) % 1.0) * size.height;
      final drift = sin(snowT * pi * 2 + f.driftPhase) * f.driftAmplitude;
      final xPos = (f.xFrac * size.width) + drift;

      if (_isWiperActive && _isInWiperPath(xPos, yPos, size)) continue;

      final rotation = f.rotation + snowT * pi * 2 * f.rotSpeed;
      final effOpacity = f.alpha;

      // 1. Ice Atmospheric Glow Corona
      final haloRadius = f.radius * (f.isCrystal ? 2.2 : 1.8);
      _snowGlowPaint.color =
          const Color(0xFFE0F7FA).withValues(alpha: effOpacity * 0.28);
      canvas.drawCircle(Offset(xPos, yPos), haloRadius, _snowGlowPaint);

      // 2. Render Hexagonal Dendrite Crystal vs Soft Flake Mote
      if (f.isCrystal && f.radius > 2.2) {
        canvas.save();
        canvas.translate(xPos, yPos);
        canvas.rotate(rotation);

        // Central Hexagonal Ice Core
        _snowCorePaint.color =
            Colors.white.withValues(alpha: effOpacity * 0.95);
        canvas.drawCircle(Offset.zero, f.radius * 0.28, _snowCorePaint);

        // 6 Main Radial Crystalline Arms
        _snowArmPaint
          ..color = const Color(0xFFE3F2FD).withValues(alpha: effOpacity * 0.90)
          ..strokeWidth = 0.9 + (f.radius > 5.0 ? 0.6 : 0.0);

        _snowBranchPaint
          ..color = const Color(0xFFBBDEFB).withValues(alpha: effOpacity * 0.75)
          ..strokeWidth = 0.6 + (f.radius > 5.0 ? 0.3 : 0.0);

        for (int a = 0; a < 6; a++) {
          final angle = a * pi / 3;
          final armEndX = cos(angle) * f.radius;
          final armEndY = sin(angle) * f.radius;

          // Main arm
          canvas.drawLine(Offset.zero, Offset(armEndX, armEndY), _snowArmPaint);

          // Sub-barb V branches along each arm
          for (int side = -1; side <= 1; side += 2) {
            final barbAngle1 = angle + side * (pi / 3);
            final barbAngle2 = angle + side * (pi / 4);
            final barbLen1 = f.radius * 0.42;
            final barbLen2 = f.radius * 0.28;

            final startDist1 = f.radius * 0.50;
            final startDist2 = f.radius * 0.75;

            // Inner V branch
            canvas.drawLine(
              Offset(cos(angle) * startDist1, sin(angle) * startDist1),
              Offset(cos(angle) * startDist1 + cos(barbAngle1) * barbLen1,
                  sin(angle) * startDist1 + sin(barbAngle1) * barbLen1),
              _snowBranchPaint,
            );

            // Outer V branch
            if (f.radius > 4.0) {
              canvas.drawLine(
                Offset(cos(angle) * startDist2, sin(angle) * startDist2),
                Offset(cos(angle) * startDist2 + cos(barbAngle2) * barbLen2,
                    sin(angle) * startDist2 + sin(barbAngle2) * barbLen2),
                _snowBranchPaint,
              );
            }
          }
        }
        canvas.restore();
      } else {
        // Soft Volumetric Snow Mote
        _snowMotePaint.shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: effOpacity * 0.95),
            const Color(0xFFE3F2FD).withValues(alpha: effOpacity * 0.60),
            Colors.transparent,
          ],
          stops: const [0.0, 0.6, 1.0],
        ).createShader(
            Rect.fromCircle(center: Offset(xPos, yPos), radius: f.radius));
        canvas.drawCircle(Offset(xPos, yPos), f.radius, _snowMotePaint);
      }
    }

    _drawSnowAccumulation(canvas, size);
  }

  void _drawSnowAccumulation(Canvas canvas, Size size) {
    // Volumetric Snow Drift Ground Haze
    final snowHaze = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          const Color(0xFFE3F2FD).withValues(alpha: 0.05),
          Colors.white.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0.35),
        ],
        stops: const [0.0, 0.75, 0.90, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, snowHaze);

    // Soft Volumetric Snow Mounds along bottom
    final r = _snowRand;
    for (int i = 0; i < 24; i++) {
      final sx = r.nextDouble() * size.width;
      final sy = size.height * (0.92 + r.nextDouble() * 0.08);
      final sr = 4.0 + r.nextDouble() * 18.0;
      final moundPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.12 + r.nextDouble() * 0.18);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(sx, sy), width: sr * 2.6, height: sr * 1.1),
        moundPaint,
      );
    }
  }

  // --- 2D Lightning & Thunderstorm (Ground-Up High-Voltage Plasma Engine) ---

  void _drawLightning(Canvas canvas, Size size) {
    for (final bolt in bolts) {
      final localT = (lightningT + bolt.triggerPhase) % 1.0;
      if (localT > 0.18) continue; // Fire during initial discharge window

      final r = Random(bolt.seed);
      final startX = size.width * bolt.xPos;
      final startY = size.height * 0.04;
      final targetY = size.height * (0.35 + bolt.lengthScale * 0.48);
      final intensity = bolt.intensity;

      // PASS 1: Synchronized Ambient Screen Flash & Strobe Rhythm
      if (localT < 0.04 ||
          (localT > 0.06 && localT < 0.08) ||
          (localT > 0.11 && localT < 0.13)) {
        final flashAlpha = localT < 0.02
            ? 0.35
            : localT < 0.04
                ? 0.20
                : localT < 0.08
                    ? 0.15
                    : 0.08;

        // Screen ambient light flash
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..color = const Color(0xFFE0F7FA)
                .withValues(alpha: flashAlpha * intensity),
        );

        // Volumetric Storm Cloud Deck Radial Flash Burst
        final cloudGlow = Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFFFFF)
                  .withValues(alpha: flashAlpha * intensity * 1.8),
              const Color(0xFF81D4FA)
                  .withValues(alpha: flashAlpha * intensity * 1.2),
              const Color(0xFFB388FF)
                  .withValues(alpha: flashAlpha * intensity * 0.5),
              Colors.transparent,
            ],
            stops: const [0.0, 0.35, 0.70, 1.0],
          ).createShader(Rect.fromCircle(
              center: Offset(startX, startY), radius: size.width * 0.50));
        canvas.drawCircle(Offset(startX, startY), size.width * 0.50, cloudGlow);
      }

      if (localT < 0.025) continue; // Brief pause before core bolt arc

      final decayAlpha = (1.0 - (localT - 0.025) / 0.155).clamp(0.0, 1.0);

      // PASS 2 & 3: Master Discharge Trunk & Fractal Fork Tendrils
      for (int fork = 0; fork < 3; fork++) {
        if (fork > 0 && !r.nextBool()) continue;

        var curX = startX + (fork == 0 ? 0.0 : (-20.0 + r.nextDouble() * 40.0));
        var curY = startY;
        final isMainTrunk = (fork == 0);

        final strokeW =
            isMainTrunk ? (2.8 + intensity * 1.8) : (1.2 + intensity * 0.8);
        final maxBranchY =
            targetY * (isMainTrunk ? 1.0 : (0.4 + r.nextDouble() * 0.4));

        final boltPath = Path()..moveTo(curX, curY);

        while (curY < maxBranchY) {
          final stepY = 16.0 + r.nextDouble() * 32.0;
          final stepX =
              (-14.0 + r.nextDouble() * 28.0) * (isMainTrunk ? 1.0 : 1.4);

          curX += stepX;
          curY += stepY;
          boltPath.lineTo(curX, curY);

          // Sub-tendril branching off the main trunk
          if (isMainTrunk && r.nextDouble() < 0.35 && curY < targetY * 0.85) {
            var subX = curX;
            var subY = curY;
            final subPath = Path()..moveTo(subX, subY);
            final subLength = 3 + r.nextInt(4);

            for (int s = 0; s < subLength; s++) {
              subX += (-18.0 + r.nextDouble() * 36.0);
              subY += 12.0 + r.nextDouble() * 25.0;
              subPath.lineTo(subX, subY);
            }

            // Sub-tendril Outer Glow
            final subHalo = Paint()
              ..color = const Color(0xFFB388FF)
                  .withValues(alpha: decayAlpha * intensity * 0.40)
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round
              ..style = PaintingStyle.stroke;
            canvas.drawPath(subPath, subHalo);

            // Sub-tendril Core Line
            final subCore = Paint()
              ..color =
                  Colors.white.withValues(alpha: decayAlpha * intensity * 0.80)
              ..strokeWidth = 1.0
              ..strokeCap = StrokeCap.round
              ..style = PaintingStyle.stroke;
            canvas.drawPath(subPath, subCore);
          }
        }

        // PASS 2: Atmospheric Electric Halo / Corona Blur (Main Trunk)
        final haloPaint = Paint()
          ..color =
              (isMainTrunk ? const Color(0xFF81D4FA) : const Color(0xFFB388FF))
                  .withValues(alpha: decayAlpha * intensity * 0.55)
          ..strokeWidth = strokeW + 7.0
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
        canvas.drawPath(boltPath, haloPaint);

        // PASS 3: Core High-Voltage Pure White Discharge Channel
        final corePaint = Paint()
          ..color = Colors.white.withValues(
              alpha: (decayAlpha * (isMainTrunk ? 1.0 : 0.85)).clamp(0.0, 1.0))
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawPath(boltPath, corePaint);
      }
    }
  }

  void _drawFogBase(Canvas canvas, Size size) {
    final mist = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withAlpha(2),
          Colors.white.withAlpha(40),
          Colors.white.withAlpha(22),
          Colors.transparent,
        ],
        stops: const [0.0, 0.22, 0.5, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, mist);
  }

  void _drawFogWisps(Canvas canvas, Size size) {
    for (final w in fogWisps) {
      final xPos = ((w.xFrac + fogT * w.speed) % 1.3) * size.width;
      final yPos = w.yFrac * size.height;
      final sx = w.stretch * w.radius;
      final wave = sin(fogT * pi * 1.5 + w.xFrac * 10) * w.radius * 0.3;

      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withAlpha((w.alpha * 255).toInt()),
            Colors.white.withAlpha((w.alpha * 50).toInt()),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(
            center: Offset(xPos + wave, yPos), radius: w.radius));
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(xPos + wave, yPos),
              width: sx * 2,
              height: w.radius * 2),
          paint);
    }

    if (scene == 'fog') {
      for (int i = 0; i < 6; i++) {
        final shaftX = size.width * (0.08 + i * 0.18);
        final sw = 12 + sin(fogT + i * 1.5) * 6;
        final shaftPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withAlpha(1),
              Colors.white.withAlpha(10),
              Colors.white.withAlpha(4),
              Colors.transparent
            ],
            stops: const [0.0, 0.18, 0.55, 1.0],
          ).createShader(
              Rect.fromLTWH(shaftX - 10, 0, 20 + fogT * 10, size.height));
        canvas.drawRect(
            Rect.fromLTWH(shaftX + sin(fogT * pi + i) * 8, 0, sw, size.height),
            shaftPaint);
      }
    }
  }

  void _drawWindLines(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withAlpha(10)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (final p in windParticles) {
      final y = size.height * p.yFrac;
      final progress = (windT * p.speed + p.phase) % 1.0;
      final sx = progress * (size.width + p.length) - p.length;
      final alpha = sin(progress * pi) * p.alpha;
      paint.color = Colors.white.withAlpha((alpha * 255).toInt());
      canvas.drawLine(Offset(sx, y), Offset(sx + p.length, y), paint);
      if (progress > 0.8) {
        paint.color = Colors.white.withAlpha((alpha * 100).toInt());
        paint.strokeWidth = 0.5;
        canvas.drawLine(
            Offset(sx + p.length, y), Offset(sx + p.length + 12, y + 2), paint);
        paint.strokeWidth = 1.5;
      }
    }
  }

  void _drawHeatShimmer(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0],
        colors: [
          Colors.transparent,
          Colors.orange.withAlpha((12 * sin(shimmerT * pi * 3)).abs().toInt()),
          Colors.transparent,
          Colors.orange
              .withAlpha((10 * cos(shimmerT * pi * 3 + 0.3)).abs().toInt()),
          Colors.transparent,
          Colors.orange
              .withAlpha((8 * sin(shimmerT * pi * 3 + 1.2)).abs().toInt()),
          Colors.transparent,
          Colors.orange
              .withAlpha((10 * cos(shimmerT * pi * 3 + 2.1)).abs().toInt()),
          Colors.transparent,
          Colors.orange
              .withAlpha((6 * sin(shimmerT * pi * 3 + 3.0)).abs().toInt()),
          Colors.transparent,
        ],
      ).createShader(
          Rect.fromLTWH(0, size.height * 0.2, size.width, size.height * 0.55));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height * 0.2, size.width, size.height * 0.55),
        paint);

    final dp = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white.withAlpha((4 * sin(shimmerT * pi * 2)).abs().toInt()),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(
          Rect.fromLTWH(0, size.height * 0.35, size.width, size.height * 0.15));
    canvas.drawRect(
        Rect.fromLTWH(0, size.height * 0.35, size.width, size.height * 0.15),
        dp);
  }

  @override
  bool shouldRepaint(covariant _WeatherAnimPainter old) =>
      old.rainT != rainT ||
      old.snowT != snowT ||
      old.cloudT != cloudT ||
      old.sunT != sunT ||
      old.lightningT != lightningT ||
      old.fogT != fogT ||
      old.shimmerT != shimmerT ||
      old.windT != windT ||
      old.wiperT != wiperT ||
      old.markT != markT ||
      old.scene != scene ||
      old.isRainy != isRainy ||
      old.isWindy != isWindy ||
      old.isHot != isHot ||
      old.enable3d != enable3d ||
      old.wiperSpeed != wiperSpeed ||
      old.wiperFreq != wiperFreq;
}
