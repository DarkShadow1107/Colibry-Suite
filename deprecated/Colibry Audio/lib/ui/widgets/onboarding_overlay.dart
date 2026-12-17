import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class OnboardingOverlay extends StatefulWidget {
  const OnboardingOverlay({super.key});

  @override
  State<OnboardingOverlay> createState() => _OnboardingOverlayState();
}

class _OnboardingOverlayState extends State<OnboardingOverlay> {
  int _index = 0;

  static const List<_OnboardingStep> _steps = [
    _OnboardingStep(
      icon: LucideIcons.slidersHorizontal,
      title: 'Equalizer',
      body: 'Drag the sliders or tap a preset. Changes are saved automatically.',
    ),
    _OnboardingStep(
      icon: LucideIcons.listMusic,
      title: 'Presets',
      body: 'Pick from built-in curves or save your own. Tap any preset to apply it instantly.',
    ),
    _OnboardingStep(
      icon: LucideIcons.wand2,
      title: 'Effects',
      body: 'Add Bass Boost, Surround, Loudness and more on top of the EQ.',
    ),
    _OnboardingStep(
      icon: LucideIcons.hand,
      title: 'Swipe to navigate',
      body: 'Swipe left or right between sections, or tap the tabs above.',
    ),
  ];

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    if (controller.onboardingComplete) return const SizedBox.shrink();
    final theme = controller.currentEffectiveTheme;
    final index = _index.clamp(0, _steps.length - 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassContainer(
        borderRadius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(_steps[index].icon, size: 14, color: theme.secondary),
                const SizedBox(width: 8),
                Text(
                  _steps[index].title.toUpperCase(),
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                _StepDots(total: _steps.length, current: index, color: theme.secondary),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => controller.markOnboardingComplete(),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(LucideIcons.x, size: 14, color: GlassColors.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 40,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  _steps[index].body,
                  key: ValueKey(index),
                  style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textSecondary, height: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (index > 0)
                  TextButton(
                    onPressed: () {
                      setState(() => _index = (_index - 1).clamp(0, _steps.length - 1));
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text('BACK', style: GlassTextStyles.labelSmall.copyWith(color: GlassColors.textMuted)),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    if (index < _steps.length - 1) {
                      setState(() => _index = (_index + 1).clamp(0, _steps.length - 1));
                    } else {
                      controller.markOnboardingComplete();
                    }
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: theme.secondary.withValues(alpha: 0.18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    index < _steps.length - 1 ? 'NEXT' : 'GOT IT',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingStep {
  final IconData icon;
  final String title;
  final String body;
  const _OnboardingStep({required this.icon, required this.title, required this.body});
}

class _StepDots extends StatelessWidget {
  final int total;
  final int current;
  final Color color;
  const _StepDots({required this.total, required this.current, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        final active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          width: active ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: active ? color : GlassColors.glassBorder,
            borderRadius: BorderRadius.circular(2.5),
          ),
        );
      }),
    );
  }
}
