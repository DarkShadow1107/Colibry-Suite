import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/moon_phase.dart';
import '../../providers/theme_settings.dart';
import '../../utils/glb_asset_validator.dart';
import '../theme/colors.dart';
import 'glass_container.dart';
import 'resilient_glb_viewer.dart';

class MoonPhaseCard extends StatelessWidget {
  const MoonPhaseCard({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final isDark = themeSettings.isDark;
    final gt = isDark ? GlassTheme.dark : GlassTheme.light;
    final moonPhase = MoonPhaseInfo.calculate();

    return GlassContainer(
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color:
                        themeSettings.colors.secondary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    moonPhase.emoji,
                    style: const TextStyle(fontSize: 18),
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
                            'Astronomical Moon Phase',
                            style: TextStyle(
                              fontSize: 14,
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
                            child: const Text(
                              '3D LUNAR',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${moonPhase.name} • ${moonPhase.illumination}% Illuminated',
                        style: TextStyle(
                          fontSize: 12,
                          color: gt.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 3D Moon Canvas & Specs
            Row(
              children: [
                // 3D Interactive Moon Model
                Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black38 : Colors.black12,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          themeSettings.colors.secondary.withValues(alpha: 0.3),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ResilientGlbViewer(
                    key: ValueKey('moon-3d-${moonPhase.name}'),
                    assetPath: GlbAssetPaths.moon,
                    alt: moonPhase.name,
                    enabled: themeSettings.enable3d,
                    reduceMotion: themeSettings.reduceMotion,
                    // Keep the moon interactive without continuously spinning
                    // the renderer on the main weather screen.
                    autoRotate: false,
                    cameraControls: true,
                    cameraOrbit: moonPhase.cameraOrbit,
                    shadowIntensity: 0.8,
                    backgroundColor: Colors.transparent,
                    fallback: _MoonModelFallback(
                      illumination: moonPhase.illumination,
                      accent: themeSettings.colors.secondary,
                      isDark: isDark,
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Specs Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(
                        gt,
                        label: 'Phase Name',
                        value: moonPhase.name,
                        accent: themeSettings.colors.secondary,
                      ),
                      const SizedBox(height: 8),
                      _buildInfoRow(
                        gt,
                        label: 'Illumination',
                        value: '${moonPhase.illumination}%',
                        accent: themeSettings.colors.primary,
                      ),
                      const SizedBox(height: 8),
                      _buildInfoRow(
                        gt,
                        label: 'Lunar Cycle Age',
                        value: '${moonPhase.ageDays} / 29.5 Days',
                        accent: Colors.amber,
                      ),
                      const SizedBox(height: 10),

                      // Illumination Progress Bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: moonPhase.illumination / 100.0,
                          minHeight: 6,
                          backgroundColor: gt.glassBorder,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            themeSettings.colors.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    GlassTheme gt, {
    required String label,
    required String value,
    required Color accent,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: gt.textMuted,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: gt.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _MoonModelFallback extends StatelessWidget {
  final double illumination;
  final Color accent;
  final bool isDark;

  const _MoonModelFallback({
    required this.illumination,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _MoonModelFallbackPainter(
        illumination: illumination,
        accent: accent,
        isDark: isDark,
      ),
      child: Center(
        child: Icon(
          Icons.nightlight_round,
          size: 46,
          color: accent.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _MoonModelFallbackPainter extends CustomPainter {
  final double illumination;
  final Color accent;
  final bool isDark;

  const _MoonModelFallbackPainter({
    required this.illumination,
    required this.accent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.31;
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: isDark ? 0.26 : 0.16),
          accent.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.7));
    canvas.drawCircle(center, radius * 1.7, glow);

    final moon = Paint()..color = const Color(0xFFD9E2F2).withAlpha(220);
    canvas.drawCircle(center, radius, moon);
    final visibleIllumination = illumination.clamp(0, 100).toDouble();
    final shadowWidth = radius * (1.0 - visibleIllumination / 100.0) * 2;
    if (shadowWidth > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center.translate(radius - shadowWidth / 2, 0),
          width: shadowWidth,
          height: radius * 2,
        ),
        Paint()..color = const Color(0xFF162033).withAlpha(190),
      );
    }
  }

  @override
  bool shouldRepaint(_MoonModelFallbackPainter oldDelegate) =>
      oldDelegate.illumination != illumination ||
      oldDelegate.accent != accent ||
      oldDelegate.isDark != isDark;
}
