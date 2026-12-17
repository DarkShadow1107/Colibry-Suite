import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';
import 'granite_screen.dart';
import 'privacy_screen.dart';
import 'theme_selector_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Text('Settings', style: GlassTextStyles.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              const SectionHeader(
                title: 'Appearance',
                icon: LucideIcons.palette,
              ),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    _Row(
                      icon: LucideIcons.palette,
                      label: 'Theme',
                      value: context.read<ThemeController>().currentTheme,
                      onTap: () => showThemeSelectorSheet(context),
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.wholeWord),
                      title: const Text('Custom theme color'),
                      value:
                          context
                              .watch<ThemeController>()
                              .currentEffectiveTheme !=
                          GlassColors.themes[context
                              .read<ThemeController>()
                              .currentTheme],
                      onChanged: (v) async {
                        final c = context.read<ThemeController>();
                        if (v) {
                          await c.setUserColor(GlassColors.accentCyan);
                        } else {
                          await c.clearUserColor();
                        }
                      },
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.monitor),
                      title: const Text('Request desktop site'),
                      value: settings.desktopMode,
                      onChanged: settings.setDesktopMode,
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.alignJustify),
                      title: const Text('Bottom toolbar'),
                      value: settings.bottomToolbar,
                      onChanged: settings.setBottomToolbar,
                    ),
                    const SizedBox(height: 8),
                    _Slider(
                      label: 'Address bar text scale',
                      value: settings.fontScale,
                      min: 0.5,
                      max: 2.0,
                      divisions: 15,
                      suffix: 'x',
                      onChanged: settings.setFontScale,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Privacy & security',
                icon: LucideIcons.shield,
              ),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.lock),
                      title: const Text('HTTPS only'),
                      subtitle: const Text('Upgrade and block HTTP sites'),
                      value: settings.httpsOnly,
                      onChanged: settings.setHttpsOnly,
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.ban),
                      title: const Text('Block ads & trackers'),
                      value: settings.adBlock,
                      onChanged: settings.setAdBlock,
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.code),
                      title: const Text('Enable JavaScript'),
                      value: settings.javaScript,
                      onChanged: settings.setJavaScript,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Data & storage',
                icon: LucideIcons.database,
              ),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.clock),
                      title: const Text('Save history'),
                      value: settings.saveHistory,
                      onChanged: settings.setSaveHistory,
                    ),
                    const SubtleDivider(indent: 32),
                    _Row(
                      icon: LucideIcons.trash2,
                      label: 'Clear browsing data',
                      value: 'Manage',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrivacyScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Connection', icon: LucideIcons.wifi),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    _UserAgentField(
                      value: settings.userAgent,
                      onChanged: settings.setUserAgent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Developer', icon: LucideIcons.code),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: [
                    _Row(
                      icon: LucideIcons.keyRound,
                      label: 'Granite engine',
                      value: _engineLabel(settings.engineMode),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GraniteScreen(),
                        ),
                      ),
                    ),
                    const SubtleDivider(indent: 32),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            LucideIcons.alertTriangle,
                            size: 14,
                            color: GlassColors.accentPink,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'WARNING: Granite engine is Stage 0 (pre-design). '
                              'It does not exist. Enabling it shows a persistent '
                              'warning. All pages still render via Gecko (Mozilla). '
                              'Only for developers tracking the project.',
                              style: GlassTextStyles.bodySmall.copyWith(
                                color: GlassColors.accentPink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'About', icon: LucideIcons.info),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    const _Row(
                      icon: LucideIcons.appWindow,
                      label: 'App',
                      value: 'Browser',
                    ),
                    const SubtleDivider(indent: 32),
                    const _Row(
                      icon: LucideIcons.tag,
                      label: 'Version',
                      value: ZenithConstants.version,
                    ),
                    const SubtleDivider(indent: 32),
                    _Row(
                      icon: LucideIcons.book,
                      label: 'Engine',
                      value: _engineLabel(settings.engineMode),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Center(
                child: Text(
                  'Browser · ${ZenithConstants.version}',
                  style: GlassTextStyles.labelSmall,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  static String _engineLabel(String mode) {
    switch (mode) {
      case ZenithConstants.engineModeGecko:
        return 'Gecko (Mozilla)';
      case ZenithConstants.engineModeGranite:
        return 'Granite (stage 0)';
      default:
        return 'Gecko (Mozilla)';
    }
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.textMuted),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            Text(
              value,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(
                LucideIcons.chevronRight,
                size: 14,
                color: GlassColors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String suffix;
  final ValueChanged<double> onChanged;
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            Text(
              '${value.toStringAsFixed(2)}$suffix',
              style: GlassTextStyles.bodySmall.copyWith(
                color: theme.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: Theme.of(context).sliderTheme.copyWith(
            activeTrackColor: theme.secondary,
            thumbColor: GlassColors.textPrimary,
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _UserAgentField extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _UserAgentField({required this.value, required this.onChanged});

  @override
  State<_UserAgentField> createState() => _UserAgentFieldState();
}

class _UserAgentFieldState extends State<_UserAgentField> {
  late final _c = TextEditingController(text: widget.value);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(LucideIcons.user, size: 16, color: GlassColors.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: _c,
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textPrimary,
            ),
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: 'Custom User-Agent (empty = auto)',
              hintStyle: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
            onSubmitted: (v) => widget.onChanged(v),
            onEditingComplete: () => widget.onChanged(_c.text),
          ),
        ),
        TextButton(
          onPressed: () {
            _c.clear();
            widget.onChanged('');
          },
          child: const Text(
            'CLEAR',
            style: TextStyle(color: GlassColors.accentPink),
          ),
        ),
      ],
    );
  }
}
