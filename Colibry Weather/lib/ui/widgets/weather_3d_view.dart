import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/moon_phase.dart';
import '../../providers/theme_settings.dart';
import '../../utils/glb_asset_validator.dart';
import '../theme/colors.dart';
import 'glass_container.dart';
import 'resilient_glb_viewer.dart';

class Weather3DModelOption {
  final String name;
  final String assetPath;
  final IconData icon;
  final String description;
  final double exposure;
  final String? cameraOrbit;

  const Weather3DModelOption({
    required this.name,
    required this.assetPath,
    required this.icon,
    required this.description,
    this.exposure = 0.9,
    this.cameraOrbit,
  });
}

class Weather3DView extends StatefulWidget {
  final int weatherCode;
  final bool isDay;
  final double temperature;

  const Weather3DView({
    super.key,
    required this.weatherCode,
    required this.isDay,
    required this.temperature,
  });

  @override
  State<Weather3DView> createState() => _Weather3DViewState();
}

class _Weather3DViewState extends State<Weather3DView> {
  Weather3DModelOption? _selectedModelOverride;
  bool _autoRotate = false;

  static final List<Weather3DModelOption> _models = [
    const Weather3DModelOption(
      name: 'Sun',
      assetPath: GlbAssetPaths.sun,
      icon: Icons.wb_sunny_rounded,
      description: 'Radiant Solar Atmospheric Model',
      exposure: 1.15,
    ),
    const Weather3DModelOption(
      name: '3D Moon Phase',
      assetPath: GlbAssetPaths.moon,
      icon: Icons.nightlight_round,
      description: 'Astronomical Lunar Model with Live Phase Angle',
      exposure: 0.85,
    ),
    const Weather3DModelOption(
      name: 'Volumetric Atmosphere',
      assetPath: GlbAssetPaths.weatherFallback,
      icon: Icons.cloud_rounded,
      description: 'Bundled atmospheric model fallback',
      exposure: 0.9,
    ),
    const Weather3DModelOption(
      name: 'Storm Atmosphere',
      assetPath: GlbAssetPaths.weatherFallback,
      icon: Icons.thunderstorm_rounded,
      description: 'Bundled storm-atmosphere model fallback',
      exposure: 0.45,
    ),
    const Weather3DModelOption(
      name: 'Earth Planet',
      assetPath: GlbAssetPaths.earth,
      icon: Icons.public_rounded,
      description: 'Terrestrial Atmosphere & Oceans',
      exposure: 0.85,
    ),
  ];

  String _getDefaultAssetForCondition() {
    final code = widget.weatherCode;
    final isDay = widget.isDay;

    if (code >= 3) return GlbAssetPaths.weatherFallback;
    return isDay ? GlbAssetPaths.sun : GlbAssetPaths.moon;
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final isDark = themeSettings.isDark;
    final reduceMotion = themeSettings.reduceMotion;
    final gt = isDark ? GlassTheme.dark : GlassTheme.light;
    final moonPhase = MoonPhaseInfo.calculate();

    final activeOption = _selectedModelOverride ??
        _models.firstWhere(
          (m) => m.assetPath == _getDefaultAssetForCondition(),
          orElse: () => _models.first,
        );
    final activeAsset = activeOption.assetPath;

    final shouldAutoRotate = _autoRotate &&
        themeSettings.enable3d &&
        !reduceMotion &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final isMoonModel = activeAsset == GlbAssetPaths.moon;
    final customOrbit =
        isMoonModel ? moonPhase.cameraOrbit : activeOption.cameraOrbit;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: GlassContainer(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color:
                          themeSettings.colors.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      activeOption.icon,
                      size: 20,
                      color: themeSettings.colors.secondary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '3D Weather Visualizer',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: gt.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: themeSettings.colors.primary
                                    .withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isMoonModel
                                    ? '${moonPhase.emoji} ${moonPhase.name.toUpperCase()}'
                                    : '3D ATMOSPHERE',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          isMoonModel
                              ? '${moonPhase.name} (${moonPhase.illumination}% Illuminated)'
                              : activeOption.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: gt.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: shouldAutoRotate
                        ? 'Pause Rotation (Save Power)'
                        : 'Enable 360 Rotation',
                    icon: Icon(
                      shouldAutoRotate
                          ? Icons.pause_circle_outline_rounded
                          : Icons.play_circle_outline_rounded,
                      color: gt.textPrimary,
                      size: 24,
                    ),
                    onPressed: () {
                      setState(() {
                        _autoRotate = !_autoRotate;
                      });
                    },
                  ),
                ],
              ),
            ),

            // 3D Canvas
            Container(
              height: 230,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: isDark ? Colors.black26 : Colors.white10,
              ),
              clipBehavior: Clip.antiAlias,
              child: ResilientGlbViewer(
                key: ValueKey('$activeAsset-$shouldAutoRotate-$customOrbit'),
                assetPath: activeAsset,
                alt: activeOption.name,
                enabled: themeSettings.enable3d,
                reduceMotion: reduceMotion,
                autoRotate: _autoRotate,
                cameraControls: true,
                cameraOrbit: customOrbit,
                exposure: activeOption.exposure,
                shadowIntensity: 0.8,
                fallback: _WeatherGlbFallback(
                  icon: activeOption.icon,
                  label: activeOption.name,
                  color: themeSettings.colors.secondary,
                  isDark: isDark,
                ),
              ),
            ),

            // Model Switcher Chips
            SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _models.length,
                itemBuilder: (context, index) {
                  final model = _models[index];
                  final isSelected = model.name == activeOption.name;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          _selectedModelOverride = model;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? themeSettings.colors.primary
                              : gt.glassWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? themeSettings.colors.secondary
                                : gt.glassBorder,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              model.icon,
                              size: 14,
                              color:
                                  isSelected ? Colors.white : gt.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              model.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color:
                                    isSelected ? Colors.white : gt.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _WeatherGlbFallback extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;

  const _WeatherGlbFallback({
    required this.icon,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WeatherGlbFallbackPainter(color: color, isDark: isDark),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: color.withValues(alpha: 0.9)),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.black54,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherGlbFallbackPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  const _WeatherGlbFallbackPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.32;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: isDark ? 0.32 : 0.18),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_WeatherGlbFallbackPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.isDark != isDark;
}
