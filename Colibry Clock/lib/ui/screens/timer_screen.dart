import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/timer_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/timer_preset.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/timer_circle.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key});

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  int _customHours = 0;
  int _customMinutes = 5;
  int _customSeconds = 0;

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TimerProvider>();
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
                    child: const Icon(Icons.hourglass_bottom_rounded,
                        size: 20, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text('TIMER',
                      style: GlassTextStyles.titleMedium.copyWith(
                        color: theme.secondary,
                        letterSpacing: 2.0,
                      )),
                ),
                const SizedBox(height: 20),
                GlassContainer(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PRESETS',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: theme.primary,
                            fontSize: 9,
                          )),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: TimerPreset.presets().map((preset) {
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              tp.addTimer(preset.label, preset.seconds);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: theme.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color:
                                        theme.primary.withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                preset.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: theme.secondary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Text('CUSTOM',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: theme.primary,
                            fontSize: 9,
                          )),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _NumberInput(
                            label: 'H',
                            value: _customHours,
                            onChanged: (v) => setState(() => _customHours = v),
                            max: 23,
                          ),
                          const Text(':',
                              style: TextStyle(
                                  fontSize: 20, color: GlassColors.textMuted)),
                          _NumberInput(
                            label: 'M',
                            value: _customMinutes,
                            onChanged: (v) =>
                                setState(() => _customMinutes = v),
                            max: 59,
                          ),
                          const Text(':',
                              style: TextStyle(
                                  fontSize: 20, color: GlassColors.textMuted)),
                          _NumberInput(
                            label: 'S',
                            value: _customSeconds,
                            onChanged: (v) =>
                                setState(() => _customSeconds = v),
                            max: 59,
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () {
                              final totalSeconds = _customHours * 3600 +
                                  _customMinutes * 60 +
                                  _customSeconds;
                              if (totalSeconds > 0) {
                                HapticFeedback.lightImpact();
                                tp.addTimer('Custom', totalSeconds);
                              }
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.primary,
                              ),
                              child: const Icon(Icons.add_rounded,
                                  color: Colors.white, size: 22),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (tp.timers.isEmpty)
                  GlassContainer(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.hourglass_empty_rounded,
                              size: 48, color: GlassColors.textMuted),
                          const SizedBox(height: 12),
                          Text('No timers active',
                              style: GlassTextStyles.bodyLarge
                                  .copyWith(color: GlassColors.textMuted)),
                          Text('Select a preset or set a custom time',
                              style: GlassTextStyles.bodySmall),
                        ],
                      ),
                    ),
                  )
                else
                  ...tp.timers.map((timer) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassContainer(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Text(
                                    timer.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: theme.secondary,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () => tp.removeTimer(timer.id),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: GlassColors.accentPink
                                            .withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Center(
                                        child: Text('x',
                                            style: TextStyle(
                                              color: GlassColors.accentPink,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            )),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TimerCircle(timer: timer),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!timer.isCompleted)
                                    _TimerBtn(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        if (timer.isRunning) {
                                          tp.pauseTimer(timer.id);
                                        } else {
                                          tp.startTimer(timer.id);
                                        }
                                      },
                                      icon: timer.isRunning
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: timer.isRunning
                                          ? GlassColors.accentOrange
                                          : GlassColors.accentMint,
                                    ),
                                  const SizedBox(width: 16),
                                  if (timer.isRunning ||
                                      timer.remainingSeconds !=
                                          timer.totalSeconds ||
                                      timer.isCompleted)
                                    _TimerBtn(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        tp.resetTimer(timer.id);
                                      },
                                      icon: Icons.refresh_rounded,
                                      color: theme.primary,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NumberInput extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int max;

  const _NumberInput({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.max,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () {
              if (value < max) onChanged(value + 1);
            },
            child: const Icon(Icons.keyboard_arrow_up_rounded,
                size: 18, color: GlassColors.textMuted),
          ),
          Container(
            width: 44,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: GlassColors.glassBorder),
            ),
            child: Text(
              value.toString().padLeft(2, '0'),
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
          ),
          GestureDetector(
            onTap: () {
              if (value > 0) onChanged(value - 1);
            },
            child: const Icon(Icons.keyboard_arrow_down_rounded,
                size: 18, color: GlassColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  fontSize: 9,
                  color: GlassColors.textMuted,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _TimerBtn extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final Color color;

  const _TimerBtn(
      {required this.onTap, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.15),
          border: Border.all(color: color.withValues(alpha: 0.35), width: 1.5),
        ),
        child: Center(child: Icon(icon, size: 24, color: color)),
      ),
    );
  }
}
