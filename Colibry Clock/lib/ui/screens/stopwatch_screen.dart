import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/stopwatch_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/lap_time_row.dart';

class StopwatchScreen extends StatefulWidget {
  const StopwatchScreen({super.key});

  @override
  State<StopwatchScreen> createState() => _StopwatchScreenState();
}

class _StopwatchScreenState extends State<StopwatchScreen> {
  void _toggleRunning() {
    final sw = context.read<StopwatchProvider>();
    if (sw.isRunning) {
      sw.stop();
    } else {
      sw.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = context.watch<StopwatchProvider>();
    final theme = context.watch<ThemeSettings>().currentTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.primary,
                      gradient: theme.gradientPrimaryToSecondary(),
                      boxShadow: [
                        BoxShadow(
                            color: theme.secondary.withValues(alpha: 0.3),
                            blurRadius: 10)
                      ],
                    ),
                    child: const Icon(Icons.timer_rounded,
                        size: 20, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text('STOPWATCH',
                      style: GlassTextStyles.titleMedium.copyWith(
                        color: theme.secondary,
                        letterSpacing: 2.0,
                      )),
                ),
                const SizedBox(height: 24),
                GlassContainer(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        sw.formattedElapsed,
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: GlassColors.textPrimary,
                          letterSpacing: 2,
                          fontFamily: 'Outfit',
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (sw.isRunning || sw.elapsed != Duration.zero)
                            Padding(
                              padding: const EdgeInsets.only(right: 20),
                              child: _ControlButton(
                                onTap: sw.isRunning ? sw.lap : sw.reset,
                                icon: sw.isRunning
                                    ? Icons.flag_rounded
                                    : Icons.refresh_rounded,
                                color: theme.primary,
                              ),
                            ),
                          _ControlButton(
                            onTap: _toggleRunning,
                            icon: sw.isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: sw.isRunning
                                ? GlassColors.accentOrange
                                : GlassColors.accentMint,
                            isLarge: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (sw.laps.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  GlassContainer(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('LAPS',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  color: theme.primary,
                                  fontSize: 9,
                                )),
                            Text('${sw.lapCount} laps',
                                style: GlassTextStyles.bodySmall),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...sw.laps.reversed.map((lap) {
                          final isBest = sw.bestLap?.lapNumber == lap.lapNumber;
                          final isWorst =
                              sw.worstLap?.lapNumber == lap.lapNumber;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: LapTimeRow(
                                lap: lap, isBest: isBest, isWorst: isWorst),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final Color color;
  final bool isLarge;

  const _ControlButton({
    required this.onTap,
    required this.icon,
    required this.color,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = isLarge ? 72.0 : 56.0;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.15),
          border: Border.all(color: color.withValues(alpha: 0.4), width: 2),
          boxShadow: [
            BoxShadow(
                color: color.withValues(alpha: 0.3),
                blurRadius: 15,
                spreadRadius: -2),
          ],
        ),
        child: Center(
          child: Icon(icon, size: isLarge ? 32 : 24, color: color),
        ),
      ),
    );
  }
}
