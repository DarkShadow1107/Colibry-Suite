import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';
import 'theme_selector_sheet.dart';
import 'privacy_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const SectionHeader(title: 'Appearance', icon: LucideIcons.palette),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RowTile(
                icon: LucideIcons.palette,
                label: 'Theme',
                value: controller.currentTheme,
                onTap: () => showThemeSelectorSheet(context, controller, theme),
              ),
              const SubtleDivider(indent: 32),
              _CustomColorToggleRow(controller: controller, theme: theme),
              if (controller.useCustomThemeColor) ...[
                const SizedBox(height: 10),
                _ColorPickerRow(
                  controller: controller,
                  theme: theme,
                  selected: controller.userThemeColor,
                  onSelect: controller.setUserThemeColor,
                ),
              ],
              const SubtleDivider(indent: 32),
              Row(
                children: [
                  const Icon(LucideIcons.sparkles, size: 16, color: GlassColors.textMuted),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Rainbow slider mode', style: GlassTextStyles.bodyMedium)),
                  Switch.adaptive(
                    value: controller.rainbowMode,
                    activeThumbColor: theme.secondary,
                    onChanged: (v) => controller.setRainbowMode(v),
                  ),
                ],
              ),
              if (!controller.rainbowMode) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(LucideIcons.droplet, size: 14, color: GlassColors.textMuted),
                    const SizedBox(width: 8),
                    Text('Slider color', style: GlassTextStyles.labelSmall.copyWith(color: GlassColors.textSecondary)),
                    const Spacer(),
                    _ColorSwatchPreview(color: controller.customSliderColor, size: 18),
                  ],
                ),
                const SizedBox(height: 6),
                _ColorPickerRow(
                  controller: controller,
                  theme: theme,
                  selected: controller.customSliderColor,
                  onSelect: controller.setCustomSliderColor,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Audio', icon: LucideIcons.activity),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.activity, size: 16, color: GlassColors.textMuted),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Spectrum analyzer', style: GlassTextStyles.bodyMedium)),
                  if (controller.isAndroid10Plus)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text('Android 10+', style: GlassTextStyles.bodySmall.copyWith(color: Colors.orangeAccent, fontSize: 9)),
                    ),
                  Switch.adaptive(
                    value: controller.spectrumEnabled,
                    activeThumbColor: theme.secondary,
                    onChanged: controller.isAndroid10Plus
                        ? null
                        : (v) => controller.setSpectrumEnabled(v),
                  ),
                ],
              ),
              const SubtleDivider(indent: 32),
              _SliderRow(
                label: 'Bass center freq',
                value: controller.bassBoostFreq,
                min: 40.0, max: 150.0, divisions: 22,
                suffix: 'Hz',
                onChanged: (v) => controller.setBassBoostFreq(v),
                theme: theme,
              ),
              const SizedBox(height: 6),
              _SliderRow(
                label: 'Bass max boost',
                value: controller.bassBoostMaxGain,
                min: 0.0, max: 25.0, divisions: 25,
                suffix: 'dB',
                onChanged: (v) => controller.setBassBoostMaxGain(v),
                theme: theme,
              ),
              const SizedBox(height: 6),
              _SliderRow(
                label: 'Loudness max boost',
                value: controller.loudnessMaxGain,
                min: 0.0, max: 30.0, divisions: 30,
                suffix: 'dB',
                onChanged: (v) => controller.setLoudnessMaxGain(v),
                theme: theme,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Per-app routing', icon: LucideIcons.smartphone),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(LucideIcons.smartphone, size: 16, color: GlassColors.textMuted),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Route audio per app', style: GlassTextStyles.bodyMedium)),
                  Switch.adaptive(
                    value: controller.perAppRoutingEnabled,
                    activeThumbColor: theme.secondary,
                    onChanged: (v) => controller.setPerAppRoutingEnabled(v),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'When enabled, you can assign a specific preset to each audio-producing app. Requires system-level audio routing on supported devices.',
                style: GlassTextStyles.bodySmall,
              ),
              const SizedBox(height: 12),
              if (controller.appRouting.isEmpty)
                Text('No apps routed yet', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted))
              else
                ...controller.appRouting.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(LucideIcons.appWindow, size: 14, color: theme.secondary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key, style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textPrimary))),
                          Text(e.value, style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary, fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(LucideIcons.x, size: 14, color: GlassColors.accentPink),
                            onPressed: () => controller.removeAppRoute(e.key),
                          ),
                        ],
                      ),
                    )),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Maintenance', icon: LucideIcons.wrench),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.rotateCcw, color: GlassColors.accentPink),
                title: Text('Reset all settings to defaults', style: GlassTextStyles.bodyMedium),
                subtitle: Text('Restores Flat preset, clears custom presets and effects', style: GlassTextStyles.bodySmall),
                onTap: () => _confirmReset(context, controller),
              ),
              const SubtleDivider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.helpCircle, color: GlassColors.textMuted),
                title: Text('Show onboarding tips again', style: GlassTextStyles.bodyMedium),
                subtitle: Text('Re-enable the section walkthrough on the home screen', style: GlassTextStyles.bodySmall),
                onTap: () => controller.resetOnboarding(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'About', icon: LucideIcons.info),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RowTile(
                icon: LucideIcons.shield,
                label: 'Privacy Policy',
                value: 'View',
                onTap: () => showPrivacyPolicySheet(context, theme),
              ),
              const SubtleDivider(indent: 32),
              _RowTile(
                icon: LucideIcons.info,
                label: 'Version',
                value: 'v0.9 Beta',
                onTap: null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmReset(BuildContext context, AudioController controller) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Reset all settings?', style: GlassTextStyles.titleSmall),
        content: Text(
          'This will reset all EQ, effects, and preferences to their default values. Custom presets will be deleted.',
          style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('CANCEL', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted)),
          ),
          TextButton(
            onPressed: () {
              controller.resetAllToDefaults();
              Navigator.pop(ctx);
            },
            child: Text('RESET', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.accentPink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _CustomColorToggleRow extends StatelessWidget {
  final AudioController controller;
  final ZenithThemeColors theme;
  const _CustomColorToggleRow({required this.controller, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const Icon(LucideIcons.droplet, size: 16, color: GlassColors.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Custom theme color', style: GlassTextStyles.bodyMedium),
                if (controller.useCustomThemeColor) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      _ColorSwatchPreview(color: controller.userThemeColor, size: 12),
                      const SizedBox(width: 6),
                      Text(
                        '#${controller.userThemeColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                        style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 10, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Switch.adaptive(
            value: controller.useCustomThemeColor,
            activeThumbColor: theme.secondary,
            onChanged: (v) {
              if (!v) {
                controller.clearCustomThemeColor();
              } else {
                controller.setUserThemeColor(controller.userThemeColor);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _RowTile({required this.icon, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.textMuted),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            Text(value, style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textSecondary)),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(LucideIcons.chevronRight, size: 16, color: GlassColors.textMuted),
            ],
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String suffix;
  final ValueChanged<double> onChanged;
  final ZenithThemeColors theme;
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            Text(
              '${value.toStringAsFixed(value == value.toInt() ? 0 : 1)} $suffix',
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Row(
          children: [
            Text(min.toStringAsFixed(0), style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 9)),
            Expanded(
              child: SliderTheme(
                data: Theme.of(context).sliderTheme.copyWith(
                  activeTrackColor: theme.secondary,
                  thumbColor: GlassColors.textPrimary,
                ),
                child: Slider(
                  value: value,
                  min: min, max: max, divisions: divisions,
                  onChanged: onChanged,
                ),
              ),
            ),
            Text(max.toStringAsFixed(0), style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 9)),
          ],
        ),
      ],
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  final AudioController controller;
  final ZenithThemeColors theme;
  final Color? selected;
  final ValueChanged<Color>? onSelect;
  const _ColorPickerRow({required this.controller, required this.theme, this.selected, this.onSelect});

  static const List<Color> palette = [
    Color(0xFF00FFE0), Color(0xFF8A2BE2), Color(0xFFFF2E93),
    Color(0xFF00FF88), Color(0xFFFFA500), Color(0xFFFFFF00),
    Color(0xFF1E88E5), Color(0xFFFF3366), Color(0xFF80FF00),
  ];

  @override
  Widget build(BuildContext context) {
    final current = selected ?? controller.userThemeColor;
    final cb = onSelect ?? (c) => controller.setUserThemeColor(c);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: palette.map((c) {
        final isSel = c.toARGB32() == current.toARGB32();
        return GestureDetector(
          onTap: () => cb(c),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSel ? Colors.white : Colors.transparent,
                width: 2.5,
              ),
              boxShadow: isSel
                  ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 8, spreadRadius: 1)]
                  : [BoxShadow(color: c.withValues(alpha: 0.2), blurRadius: 4)],
            ),
            child: isSel
                ? const Icon(LucideIcons.check, size: 14, color: Colors.black87)
                : null,
          ),
        );
      }).toList(),
    );
  }
}

class _ColorSwatchPreview extends StatelessWidget {
  final Color color;
  final double size;
  const _ColorSwatchPreview({required this.color, required this.size});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 0.6),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 3)],
      ),
    );
  }
}
