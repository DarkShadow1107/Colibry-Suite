import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';

enum AudioSection { equalizer, presets, effects, system, about }

class SectionNavBar extends StatelessWidget {
  final AudioSection current;
  final ValueChanged<AudioSection> onChange;
  const SectionNavBar({super.key, required this.current, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = GlassColors.themes[controller.currentTheme] ??
        GlassColors.themes['Midnight Aurora']!;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: AudioSection.values.map((s) {
            final selected = s == current;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChange(s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? theme.secondary.withValues(alpha: 0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_iconFor(s), size: 14, color: selected ? theme.secondary : GlassColors.textMuted),
                      const SizedBox(width: 6),
                      Text(
                        _labelFor(s).toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                          color: selected ? theme.secondary : GlassColors.textMuted,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  IconData _iconFor(AudioSection s) {
    switch (s) {
      case AudioSection.equalizer: return LucideIcons.slidersHorizontal;
      case AudioSection.presets: return LucideIcons.listMusic;
      case AudioSection.effects: return LucideIcons.wand2;
      case AudioSection.system: return LucideIcons.smartphone;
      case AudioSection.about: return LucideIcons.info;
    }
  }

  String _labelFor(AudioSection s) {
    switch (s) {
      case AudioSection.equalizer: return 'EQ';
      case AudioSection.presets: return 'Presets';
      case AudioSection.effects: return 'Effects';
      case AudioSection.system: return 'System';
      case AudioSection.about: return 'About';
    }
  }
}
