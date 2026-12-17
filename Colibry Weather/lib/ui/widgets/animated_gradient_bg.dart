import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/sky_cycle.dart';
import '../../models/weather_data.dart';
import '../../models/forecast_data.dart';
import '../../models/location_data.dart';
import 'weather_animations.dart';

class AnimatedGradientBg extends StatefulWidget {
  final Widget child;

  const AnimatedGradientBg({super.key, required this.child});

  @override
  State<AnimatedGradientBg> createState() => _AnimatedGradientBgState();
}

class _AnimatedGradientBgState extends State<AnimatedGradientBg>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _blobController;
  late AnimationController _sceneController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _blobController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    );
    _sceneController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );

    final reduce = context.read<ThemeSettings>().reduceMotion;
    if (reduce) {
      _blobController.value = 0.5;
      _sceneController.value = 0.5;
    } else {
      _blobController.repeat();
      _sceneController.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _blobController.stop();
      _sceneController.stop();
    } else if (state == AppLifecycleState.resumed) {
      final reduce = context.read<ThemeSettings>().reduceMotion;
      if (!reduce && !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
        if (!_blobController.isAnimating) _blobController.repeat();
        if (!_sceneController.isAnimating) _sceneController.repeat();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _blobController.dispose();
    _sceneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Repaint the expensive animated scene only when its actual inputs
    // change. AQI, warnings, units, and loading-state notifications should
    // not rebuild the full-screen background.
    final weather = context.select<WeatherProvider, WeatherData?>(
      (provider) => provider.currentWeather,
    );
    final location = context.select<WeatherProvider, LocationData?>(
      (provider) => provider.currentLocation,
    );
    final today = context.select<WeatherProvider, DailyForecast?>((provider) {
      final forecast = provider.dailyForecast;
      return forecast.isEmpty ? null : forecast.first;
    });
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.colors;
    final reduceMotion = themeSettings.reduceMotion;

    final foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final animate = !reduceMotion && !MediaQuery.disableAnimationsOf(context) && foreground && TickerMode.of(context);
    if (!animate && _blobController.isAnimating) {
      _blobController.stop();
      _sceneController.stop();
    } else if (animate && !_blobController.isAnimating) {
      _blobController.value = 0.0;
      _blobController.repeat();
      _sceneController.value = 0.0;
      _sceneController.repeat();
    }

    final sceneType =
        _sceneType(weather?.weatherCode ?? 0, weather?.isDay ?? true);
    final moonTimes = weather == null || location == null
        ? const MoonTimes()
        : SkyEvents.moonTimes(
            localDate: weather.localTime,
            utcOffsetSeconds: weather.utcOffsetSeconds,
            latitude: location.latitude,
            longitude: location.longitude,
          );
    final lighting = SkyLighting.forWeather(
      weather: weather,
      sunrise: today?.sunrise,
      sunset: today?.sunset,
      moonTimes: moonTimes,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_blobController, _sceneController]),
            builder: (context, child) {
              return CustomPaint(
                painter: _ScenePainter(
                  animation: _blobController.value,
                  sceneT: _sceneController.value,
                  sceneType: sceneType,
                  weatherCode: weather?.weatherCode ?? 0,
                  isDay: weather?.isDay ?? true,
                  lighting: lighting,
                  theme: theme,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
        if (!reduceMotion)
          Positioned.fill(
            child: RepaintBoundary(
              child: WeatherAnimations(
                weatherCode: weather?.weatherCode ?? 0,
                isDay: weather?.isDay ?? true,
                theme: theme,
                windSpeed: weather?.windSpeed ?? 0,
                temperature: weather?.temperature ?? 20,
                // Painted rain/wiper effects are independent of GLB models.
                enable3d: true,
                showWiper: themeSettings.showWiper,
                wiperSpeed: themeSettings.wiperSpeed,
                wiperFreq: themeSettings.wiperFreq,
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

enum SceneType {
  sunny,
  night,
  cloudy,
  overcast,
  rain,
  storm,
  snow,
  fog,
}

SceneType _sceneType(int code, bool isDay) {
  if (code == 0) return isDay ? SceneType.sunny : SceneType.night;
  if (code >= 1 && code <= 2) return SceneType.cloudy;
  if (code == 3) return SceneType.overcast;
  if (code >= 45 && code <= 48) return SceneType.fog;
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) {
    return SceneType.rain;
  }
  if ((code >= 71 && code <= 77) || (code >= 85 && code <= 86)) {
    return SceneType.snow;
  }
  if (code >= 95) return SceneType.storm;
  return isDay ? SceneType.sunny : SceneType.night;
}

class _ScenePainter extends CustomPainter {
  final double animation;
  final double sceneT;
  final SceneType sceneType;
  final int weatherCode;
  final bool isDay;
  final SkyLighting lighting;
  final ZenithThemeColors theme;

  _ScenePainter({
    required this.animation,
    required this.sceneT,
    required this.sceneType,
    required this.weatherCode,
    required this.isDay,
    required this.lighting,
    required this.theme,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = theme.background,
    );

    if (theme.background == const Color(0xFF000000)) return;

    _drawSkyGradient(canvas, size);
    _drawAtmosphere(canvas, size);

    if (!isDay) {
      _drawStars(canvas, size);
    }

    switch (sceneType) {
      case SceneType.sunny:
      case SceneType.night:
        break;
      case SceneType.cloudy:
        _drawCloudLayers(canvas, size);
        break;
      case SceneType.overcast:
        _drawCloudLayers(canvas, size);
        break;
      case SceneType.rain:
        _drawCloudLayers(canvas, size);
        _drawRainBackground(canvas, size);
        break;
      case SceneType.storm:
        _drawStormClouds(canvas, size);
        _drawRainBackground(canvas, size);
        break;
      case SceneType.snow:
        _drawCloudLayers(canvas, size);
        _drawSnowAccumulation(canvas, size);
        break;
      case SceneType.fog:
        _drawFogBanks(canvas, size);
        break;
    }

    _drawDynamicBlobs(canvas, size);
    _drawVignette(canvas, size);
  }

  void _drawSkyGradient(Canvas canvas, Size size) {
    final colors = _skyColors();
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..shader = gradient,
    );
  }

  List<Color> _skyColors() {
    if (lighting.isWarm && weatherCode == 0) {
      final warmth = lighting.warmth;
      final base = lighting.period == SkyPeriod.moonrise ||
              lighting.period == SkyPeriod.moonset
          ? const [
              Color(0xFF081225),
              Color(0xFF172A4B),
              Color(0xFFB56A5C),
              Color(0xFFFFA35C)
            ]
          : const [
              Color(0xFF345B91),
              Color(0xFF7EA4C9),
              Color(0xFFFFB36B),
              Color(0xFFE66D55)
            ];
      return base
          .map((color) =>
              Color.lerp(color, const Color(0xFFFF8A5B), warmth * 0.28)!)
          .toList();
    }
    if (!isDay) {
      switch (sceneType) {
        case SceneType.sunny:
        case SceneType.night:
        case SceneType.cloudy:
          return [
            const Color(0xFF0A0A1A),
            const Color(0xFF0D1B2A),
            const Color(0xFF1B2838),
            const Color(0xFF16213E),
            const Color(0xFF1A1A2E),
            const Color(0xFF0D1117),
          ];
        case SceneType.overcast:
          return [
            const Color(0xFF0A0A14),
            const Color(0xFF141428),
            const Color(0xFF1A1A30),
            const Color(0xFF1E1E34),
            const Color(0xFF222238),
            const Color(0xFF18182C),
          ];
        case SceneType.rain:
          return [
            const Color(0xFF08081A),
            const Color(0xFF0A0A1E),
            const Color(0xFF0D0D22),
            const Color(0xFF111128),
            const Color(0xFF14142C),
            const Color(0xFF0E0E22),
          ];
        case SceneType.storm:
          return [
            const Color(0xFF050510),
            const Color(0xFF0A0A18),
            const Color(0xFF0F0D1E),
            const Color(0xFF1A1030),
            const Color(0xFF2D1540),
            const Color(0xFF1A0A2E),
          ];
        case SceneType.snow:
          return [
            const Color(0xFF141428),
            const Color(0xFF1A1A34),
            const Color(0xFF222244),
            const Color(0xFF2A2A4E),
            const Color(0xFF32325A),
            const Color(0xFF262648),
          ];
        case SceneType.fog:
          return [
            const Color(0xFF121220),
            const Color(0xFF18182A),
            const Color(0xFF202038),
            const Color(0xFF282846),
            const Color(0xFF303058),
            const Color(0xFF242442),
          ];
      }
    }

    switch (sceneType) {
      case SceneType.sunny:
        return [
          const Color(0xFF0D47A1),
          const Color(0xFF1565C0),
          const Color(0xFF42A5F5),
          const Color(0xFF90CAF9),
          const Color(0xFFB3D4F2),
          const Color(0xFF8DB6DE),
        ];
      case SceneType.night:
        return [
          const Color(0xFF050914),
          const Color(0xFF0D1B2A),
          const Color(0xFF1B2838),
          const Color(0xFF1A1A2E),
          const Color(0xFF16213E),
          const Color(0xFF1A1A2E),
        ];
      case SceneType.cloudy:
        return [
          const Color(0xFF455A64),
          const Color(0xFF546E7A),
          const Color(0xFF78909C),
          const Color(0xFF90A4AE),
          const Color(0xFFB0BEC5),
          const Color(0xFFCFD8DC),
        ];
      case SceneType.overcast:
        return [
          const Color(0xFF37474F),
          const Color(0xFF455A64),
          const Color(0xFF546E7A),
          const Color(0xFF607D8B),
          const Color(0xFF78909C),
          const Color(0xFF90A4AE),
        ];
      case SceneType.rain:
        return [
          const Color(0xFF1A237E),
          const Color(0xFF263238),
          const Color(0xFF37474F),
          const Color(0xFF455A64),
          const Color(0xFF546E7A),
          const Color(0xFF607D8B),
        ];
      case SceneType.storm:
        return [
          const Color(0xFF0D0D1A),
          const Color(0xFF1A1A2E),
          const Color(0xFF16213E),
          const Color(0xFF2D1B4E),
          const Color(0xFF4A1A3A),
          const Color(0xFF3D1A2E),
        ];
      case SceneType.snow:
        return [
          const Color(0xFF607D8B),
          const Color(0xFF78909C),
          const Color(0xFF90A4AE),
          const Color(0xFFB0BEC5),
          const Color(0xFFE0E0E0),
          const Color(0xFFF5F5F5),
        ];
      case SceneType.fog:
        return [
          const Color(0xFF546E7A),
          const Color(0xFF607D8B),
          const Color(0xFF78909C),
          const Color(0xFF90A4AE),
          const Color(0xFFB0BEC5),
          const Color(0xFFCFD8DC),
        ];
    }
  }

  void _drawAtmosphere(Canvas canvas, Size size) {
    // Horizon haze for depth
    final hazePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withAlpha(0),
          Colors.white.withAlpha(8),
          Colors.white.withAlpha(18),
          Colors.white.withAlpha(8),
        ],
        stops: const [0.0, 0.4, 0.7, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, hazePaint);
  }

  void _drawVignette(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.transparent,
          Colors.black.withAlpha(40),
          Colors.black.withAlpha(80),
        ],
        stops: const [0.6, 0.85, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, paint);
  }

  void _drawStars(Canvas canvas, Size size) {
    final r = Random(7);
    for (int i = 0; i < 60; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height * 0.7;
      final twinkle = (sin(sceneT * pi * 4 + i) + 1) / 2;
      final alpha = (80 + 175 * twinkle).toInt();
      final radius = 0.5 + twinkle * 1.2;

      final paint = Paint()..color = Colors.white.withAlpha(alpha);
      canvas.drawCircle(Offset(x, y), radius, paint);

      if (twinkle > 0.6) {
        final glow = Paint()
          ..color = Colors.white.withAlpha((alpha * 0.2).toInt());
        canvas.drawCircle(Offset(x, y), radius + 3, glow);
      }
    }
  }

  void _drawCloudLayers(Canvas canvas, Size size) {
    final t = sceneT;
    final isDark =
        sceneType == SceneType.overcast || sceneType == SceneType.rain;
    final night = !isDay;

    // Far cloud layer (slow, faint)
    for (int i = 0; i < 4; i++) {
      final cx = ((i * 0.3 + t * 0.02) % 1.4) * size.width - size.width * 0.2;
      final cy = size.height * (0.05 + i * 0.12);
      final w = size.width * 0.5;
      final h = w * 0.2;

      final baseAlpha = isDark ? 8 : 15;
      final alpha = night ? (baseAlpha ~/ 2) : baseAlpha;
      final paint = Paint()..color = Colors.white.withAlpha(alpha);
      final path = Path();
      path.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: h * 0.6));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.3, cy - h * 0.1), radius: h * 0.5));
      path.addOval(
          Rect.fromCircle(center: Offset(cx + w * 0.6, cy), radius: h * 0.5));
      canvas.drawPath(path, paint);
    }

    // Mid cloud layer (closer, more opaque)
    for (int i = 0; i < 3; i++) {
      final cx =
          ((i * 0.4 + t * 0.04 + 0.2) % 1.4) * size.width - size.width * 0.2;
      final cy = size.height * (0.2 + i * 0.15);
      final w = size.width * (0.35 + i * 0.05);
      final h = w * 0.3;

      final baseAlpha = isDark ? 18 : 30;
      final alpha = night ? (baseAlpha ~/ 2) : baseAlpha;
      final paint = Paint()..color = Colors.white.withAlpha(alpha);
      final path = Path();
      path.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: h * 0.6));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.25, cy - h * 0.15), radius: h * 0.5));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.55, cy + h * 0.05), radius: h * 0.45));
      canvas.drawPath(path, paint);
    }
  }

  void _drawStormClouds(Canvas canvas, Size size) {
    final t = sceneT;

    for (int i = 0; i < 5; i++) {
      final cx = ((i * 0.25 + t * 0.03) % 1.3) * size.width - size.width * 0.15;
      final cy = size.height * (0.0 + i * 0.12);
      final w = size.width * (0.4 + i * 0.08);
      final h = w * 0.35;

      final paint = Paint()
        ..color = const Color(0xFF2D1B4E).withAlpha(40 + i * 10);
      final path = Path();
      path.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: h * 0.7));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.3, cy - h * 0.2), radius: h * 0.55));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.6, cy + h * 0.05), radius: h * 0.5));
      canvas.drawPath(path, paint);
    }

    // Low hanging storm cloud
    for (int i = 0; i < 3; i++) {
      final cx = ((i * 0.5 + t * 0.05) % 1.2) * size.width - size.width * 0.1;
      final cy = size.height * 0.05;
      final w = size.width * 0.6;
      final h = w * 0.3;
      final paint = Paint()..color = const Color(0xFF1A0A2E).withAlpha(60);
      final path = Path();
      path.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: h * 0.8));
      path.addOval(Rect.fromCircle(
          center: Offset(cx + w * 0.4, cy - h * 0.3), radius: h * 0.6));
      canvas.drawPath(path, paint);
    }
  }

  void _drawRainBackground(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withAlpha(3),
          Colors.white.withAlpha(12),
          Colors.white.withAlpha(8),
        ],
        stops: const [0.0, 0.4, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, paint);

    // Subtle rain streaks at depth
    final r = Random(13);
    final streakPaint = Paint()
      ..color = Colors.white.withAlpha(6)
      ..strokeWidth = 0.5;
    for (int i = 0; i < 30; i++) {
      final x = r.nextDouble() * size.width;
      final y = r.nextDouble() * size.height * 0.8;
      canvas.drawLine(
        Offset(x, y),
        Offset(x - 1.5, y + 15 + r.nextDouble() * 20),
        streakPaint,
      );
    }
  }

  void _drawFogBanks(Canvas canvas, Size size) {
    final t = sceneT;

    for (int i = 0; i < 5; i++) {
      final cx = ((i * 0.3 + t * 0.01) % 1.3) * size.width;
      final cy = size.height * (0.2 + i * 0.15);
      final r = size.width * (0.2 + i * 0.05);

      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withAlpha(20 - i * 3),
            Colors.white.withAlpha(8 - i * 2),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r));
      canvas.drawCircle(Offset(cx, cy), r, paint);
    }
  }

  void _drawSnowAccumulation(Canvas canvas, Size size) {
    final snowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withAlpha(0),
          Colors.white.withAlpha(5),
          Colors.white.withAlpha(20),
        ],
        stops: const [0.85, 0.95, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Offset.zero & size, snowPaint);

    // Snow mounds at bottom
    final moundPaint = Paint()..color = Colors.white.withAlpha(25);
    final path = Path();
    path.moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 2) {
      final y = size.height - (5 + sin(x * 0.05 + sceneT * 0.5) * 8);
      path.lineTo(x, y);
    }
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, moundPaint);
  }

  void _drawDynamicBlobs(Canvas canvas, Size size) {
    final effects = _getEffects(size);
    for (final effect in effects) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            effect.color.withAlpha(89),
            effect.color.withAlpha(13),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(
          center: effect.center,
          radius: effect.radius,
        ));
      canvas.drawCircle(effect.center, effect.radius, paint);
    }
  }

  List<_EffectBlob> _getEffects(Size size) {
    final t = animation;
    switch (sceneType) {
      case SceneType.sunny:
        final warmSky = lighting.isWarm;
        return [
          _EffectBlob(
            center: Offset(size.width * 0.7, size.height * 0.6),
            radius: size.width * 0.35,
            color: warmSky ? const Color(0xFFFFA35C) : const Color(0xFF90CAF9),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.2 + sin(t * 2 * pi) * 0.08),
              size.height * (0.8 + cos(t * 2 * pi + 1) * 0.05),
            ),
            radius: size.width * 0.25,
            color: warmSky ? const Color(0xFFFFD180) : const Color(0xFFB3D4F2),
          ),
        ];
      case SceneType.night:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.5 + sin(t * 2 * pi) * 0.1),
              size.height * (0.6 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.4,
            color: const Color(0xFF1A237E),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.8 + cos(t * 2 * pi + 2) * 0.08),
              size.height * (0.3 + sin(t * 2 * pi + 0.5) * 0.06),
            ),
            radius: size.width * 0.3,
            color: const Color(0xFF0D1B2A),
          ),
        ];
      case SceneType.cloudy:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.3 + sin(t * 2 * pi) * 0.12),
              size.height * (0.7 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.5,
            color: const Color(0xFF78909C),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.7 + cos(t * 2 * pi + 2) * 0.1),
              size.height * (0.5 + sin(t * 2 * pi + 0.5) * 0.1),
            ),
            radius: size.width * 0.4,
            color: const Color(0xFFB0BEC5),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.1 + sin(t * 2 * pi + 3) * 0.08),
              size.height * (0.3 + cos(t * 2 * pi + 1.5) * 0.06),
            ),
            radius: size.width * 0.35,
            color: const Color(0xFF90A4AE),
          ),
        ];
      case SceneType.overcast:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.5 + sin(t * 2 * pi) * 0.1),
              size.height * (0.5 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.6,
            color: const Color(0xFF546E7A),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.3 + cos(t * 2 * pi + 2) * 0.08),
              size.height * (0.8 + sin(t * 2 * pi + 0.5) * 0.06),
            ),
            radius: size.width * 0.45,
            color: const Color(0xFF455A64),
          ),
        ];
      case SceneType.rain:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.25 + sin(t * 2 * pi) * 0.1),
              size.height * (0.3 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.5,
            color: const Color(0xFF37474F),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.75 + cos(t * 2 * pi + 2) * 0.08),
              size.height * (0.6 + sin(t * 2 * pi + 0.5) * 0.1),
            ),
            radius: size.width * 0.45,
            color: const Color(0xFF455A64),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.5 + sin(t * 2 * pi + 3) * 0.08),
              size.height * (0.85 + cos(t * 2 * pi + 1.5) * 0.05),
            ),
            radius: size.width * 0.5,
            color: theme.primary.withAlpha(60),
          ),
        ];
      case SceneType.storm:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.3 + sin(t * 2 * pi) * 0.12),
              size.height * (0.2 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.5,
            color: const Color(0xFF2D1B4E),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.7 + cos(t * 2 * pi + 2) * 0.1),
              size.height * (0.5 + sin(t * 2 * pi + 0.5) * 0.12),
            ),
            radius: size.width * 0.45,
            color: const Color(0xFF4A1A3A),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.5 + sin(t * 2 * pi + 3) * 0.08),
              size.height * (0.8 + cos(t * 2 * pi + 1.5) * 0.06),
            ),
            radius: size.width * 0.4,
            color: theme.tertiary.withAlpha(50),
          ),
        ];
      case SceneType.snow:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.4 + sin(t * 2 * pi) * 0.12),
              size.height * (0.3 + cos(t * 2 * pi + 1) * 0.08),
            ),
            radius: size.width * 0.5,
            color: const Color(0xFFCFD8DC),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.7 + cos(t * 2 * pi + 2) * 0.1),
              size.height * (0.6 + sin(t * 2 * pi + 0.5) * 0.08),
            ),
            radius: size.width * 0.4,
            color: const Color(0xFFECEFF1),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.9 + sin(t * 2 * pi + 3) * 0.06),
              size.height * (0.9 + cos(t * 2 * pi + 1.5) * 0.04),
            ),
            radius: size.width * 0.3,
            color: Colors.white.withAlpha(40),
          ),
        ];
      case SceneType.fog:
        return [
          _EffectBlob(
            center: Offset(
              size.width * (0.35 + sin(t * 2 * pi) * 0.1),
              size.height * (0.3 + cos(t * 2 * pi + 1) * 0.06),
            ),
            radius: size.width * 0.55,
            color: const Color(0xFFB0BEC5),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.65 + cos(t * 2 * pi + 2) * 0.08),
              size.height * (0.5 + sin(t * 2 * pi + 0.5) * 0.06),
            ),
            radius: size.width * 0.5,
            color: const Color(0xFFCFD8DC),
          ),
          _EffectBlob(
            center: Offset(
              size.width * (0.5 + sin(t * 2 * pi + 3) * 0.06),
              size.height * (0.75 + cos(t * 2 * pi + 1.5) * 0.04),
            ),
            radius: size.width * 0.6,
            color: const Color(0xFF90A4AE),
          ),
        ];
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      animation != old.animation ||
      sceneT != old.sceneT ||
      sceneType != old.sceneType ||
      isDay != old.isDay ||
      weatherCode != old.weatherCode ||
      lighting != old.lighting ||
      theme != old.theme;
}

class _EffectBlob {
  final Offset center;
  final double radius;
  final Color color;
  _EffectBlob({
    required this.center,
    required this.radius,
    required this.color,
  });
}

class _Droplet {
  double x;
  double y;
  double radius;
  double alpha;
  double speed;
  double phase;
  double wobble;
  _Droplet(this.x, this.y, this.radius, this.alpha, this.speed, this.phase,
      this.wobble);
}

class _WaterDropletOverlay extends StatefulWidget {
  final double animValue;
  final bool isRainy;
  const _WaterDropletOverlay({required this.animValue, required this.isRainy});

  @override
  State<_WaterDropletOverlay> createState() => _WaterDropletOverlayState();
}

class _WaterDropletOverlayState extends State<_WaterDropletOverlay>
    with SingleTickerProviderStateMixin {
  late List<_Droplet> _droplets;
  final _rand = Random(29);

  @override
  void initState() {
    super.initState();
    _droplets = List.generate(80, (_) => _randomDroplet());
  }

  _Droplet _randomDroplet() => _Droplet(
        _rand.nextDouble(),
        _rand.nextDouble(),
        2.0 + _rand.nextDouble() * 7.0,
        0.15 + _rand.nextDouble() * 0.55,
        0.001 + _rand.nextDouble() * 0.008,
        _rand.nextDouble() * pi * 2,
        _rand.nextDouble() * 0.5,
      );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DropletPainter(
          animValue: widget.animValue,
          isRainy: widget.isRainy,
          droplets: _droplets,
        ),
      ),
    );
  }
}

class _DropletPainter extends CustomPainter {
  final double animValue;
  final bool isRainy;
  final List<_Droplet> droplets;

  _DropletPainter({
    required this.animValue,
    required this.isRainy,
    required this.droplets,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = animValue;
    for (final d in droplets) {
      final age = (t * d.speed * 2 + d.phase) % 1.0;
      if (age < 0.1) {
        d.x = _rand.nextDouble();
        d.y = _rand.nextDouble();
        d.radius = 2.0 + _rand.nextDouble() * 7.0;
        d.alpha = 0.15 + _rand.nextDouble() * 0.55;
      }

      final fadeIn = (age / 0.15).clamp(0.0, 1.0);
      final fadeOut = ((1.0 - age) / 0.1).clamp(0.0, 1.0);
      final visible = fadeIn * fadeOut;
      if (visible < 0.01) continue;

      final wobble = sin(t * pi * 2 + d.phase) * d.wobble * 0.5;
      final xPos = (d.x + wobble * 0.02) * size.width;
      final yPos = (d.y + age * 0.05) * size.height;
      final r = d.radius;
      final alpha = (d.alpha * visible * 255).toInt().clamp(0, 255);

      final body = Paint()
        ..color = const Color(0xFF90CAF9).withAlpha((alpha ~/ 3));
      canvas.drawCircle(Offset(xPos, yPos), r, body);

      final rim = Paint()
        ..color = Colors.white.withAlpha((alpha * 0.4).toInt().clamp(0, 255))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6;
      canvas.drawCircle(Offset(xPos, yPos), r * 0.95, rim);

      final hi = Paint()
        ..color = Colors.white.withAlpha((alpha * 0.7).toInt().clamp(0, 255));
      canvas.drawCircle(Offset(xPos - r * 0.2, yPos - r * 0.2), r * 0.25, hi);

      final hiSm = Paint()
        ..color = Colors.white.withAlpha((alpha * 0.5).toInt().clamp(0, 255));
      canvas.drawCircle(
          Offset(xPos + r * 0.15, yPos + r * 0.25), r * 0.12, hiSm);

      final shadow = Paint()
        ..color = Colors.black.withAlpha((alpha * 0.15).toInt().clamp(0, 255));
      canvas.drawCircle(Offset(xPos + 0.8, yPos + 0.8), r * 0.8, shadow);
    }
  }

  @override
  bool shouldRepaint(_DropletPainter old) => old.animValue != animValue;
}

final _rand = Random(29);
