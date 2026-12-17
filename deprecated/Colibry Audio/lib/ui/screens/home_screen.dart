import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/eq_slider.dart';
import '../widgets/eq_graph_widget.dart';
import '../widgets/now_playing_strip.dart';
import '../widgets/quick_action_chips.dart';
import '../widgets/onboarding_overlay.dart';
import '../widgets/section_nav_bar.dart';
import 'presets_page.dart';
import 'effects_page.dart';
import 'system_page.dart';
import 'about_page.dart';
import 'settings_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AudioSection _section = AudioSection.equalizer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 14),
                  Center(
                    child: SectionNavBar(
                      current: _section,
                      onChange: (s) => setState(() => _section = s),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(_section),
                        child: _buildSection(context, isWide),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, bool isWide) {
    switch (_section) {
      case AudioSection.equalizer: return _EqualizerSection(isWide: isWide);
      case AudioSection.presets: return const PresetsPage();
      case AudioSection.effects: return const EffectsPage();
      case AudioSection.system: return const SystemPage();
      case AudioSection.about: return const AboutPage();
    }
  }

  Widget _buildHeader() {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    return Row(
      children: [
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: theme.gradientPrimaryToSecondary() ??
                LinearGradient(colors: [theme.primary, theme.secondary]),
            boxShadow: [BoxShadow(color: theme.secondary.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3))],
          ),
          child: const Icon(LucideIcons.sliders, color: GlassColors.textPrimary, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('COLIBRY AUDIO',
                  style: GlassTextStyles.titleMedium.copyWith(fontWeight: FontWeight.w900, letterSpacing: 1.0, fontSize: 18)),
              Text('SYSTEM INTEGRATED DSP',
                  style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary, fontSize: 9)),
            ],
          ),
        ),
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            shape: BoxShape.circle,
            border: Border.all(color: GlassColors.glassBorder),
          ),
          child: IconButton(
            icon: const Icon(LucideIcons.settings, size: 18, color: GlassColors.textSecondary),
            onPressed: () => _openSettings(context),
            splashRadius: 18,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const _SettingsRoute(),
      ),
    );
  }
}

class _SettingsRoute extends StatelessWidget {
  const _SettingsRoute();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft, color: GlassColors.textPrimary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Text('Settings', style: GlassTextStyles.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              const Expanded(child: SettingsPage()),
            ],
          ),
        ),
      ),
    );
  }
}

class _EqualizerSection extends StatelessWidget {
  final bool isWide;
  const _EqualizerSection({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OnboardingOverlay().animate().fadeIn(duration: 400.ms),
              const SizedBox(height: 10),
              const NowPlayingStrip().animate().fadeIn(duration: 400.ms),
              const SizedBox(height: 12),
              const QuickActionChips().animate().fadeIn(duration: 400.ms, delay: 60.ms),
              const SizedBox(height: 14),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.slidersHorizontal, size: 12, color: theme.primary),
                            const SizedBox(width: 6),
                            Text('EQUALIZER',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  color: theme.primary,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w700,
                                )),
                          ],
                        ),
                        Row(
                          children: [
                            Text('POWER ',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  color: controller.eqEnabled ? theme.secondary : GlassColors.textMuted,
                                  fontSize: 9,
                                  letterSpacing: 1.2,
                                )),
                            const _EqToggleWidget(),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _PresetSelector(),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        AudioController.descriptionFor(controller.currentPreset),
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: GlassColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 230,
                      child: _buildEqualizerSliders(context, horizontalScroll: true),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: GlassColors.glassWhite.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
                      ),
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                      child: EqGraphWidget(gains: controller.bandGains, color: theme.secondary),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 500.ms, delay: 100.ms),
              const SizedBox(height: 12),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.wand2, size: 12, color: theme.primary),
                            const SizedBox(width: 6),
                            Text('EFFECTS',
                                style: GlassTextStyles.labelSmall.copyWith(
                                  color: theme.primary,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w700,
                                )),
                          ],
                        ),
                        Text('Adjust on the Effects tab', style: GlassTextStyles.bodySmall.copyWith(fontSize: 10)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _MiniEffects(),
                  ],
                ),
              ).animate().fadeIn(duration: 500.ms, delay: 200.ms),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GlassContainer(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      elevated: false,
                      child: Row(
                        children: [
                          Icon(LucideIcons.rotateCcw, size: 14, color: GlassColors.accentPink),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('Reset to defaults', style: GlassTextStyles.bodyMedium),
                          ),
                          TextButton(
                            onPressed: () => _confirmReset(context, controller),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(0, 28),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text('RESET',
                                style: GlassTextStyles.labelSmall.copyWith(color: GlassColors.accentPink, letterSpacing: 1.2)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmReset(BuildContext context, AudioController controller) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Reset to defaults?', style: GlassTextStyles.titleSmall),
        content: Text(
          'This will reset all EQ, effects, and preferences to factory defaults. Custom presets will be deleted.',
          style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted))),
          TextButton(
            onPressed: () { controller.resetAllToDefaults(); Navigator.pop(ctx); },
            child: Text('RESET', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.accentPink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildEqualizerSliders(BuildContext context, {bool horizontalScroll = true}) {
    final controller = context.watch<AudioController>();
    final List<String> bands = controller.eqBands;
    final slidersList = List.generate(
      bands.length,
      (index) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: SizedBox(
          width: 56,
          child: EqSlider(bandIndex: index, label: bands[index]),
        ),
      ),
    );
    return ListView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      children: slidersList,
    );
  }
}

class _PresetSelector extends StatelessWidget {
  static const Set<String> _builtIns = {
    'Flat', 'Bass Boost', 'Treble Boost', 'Powerful', 'Vocal Boost', 'Electronic',
    'Rock', 'Pop', 'Jazz', 'Classical', 'Hip Hop', 'R&B', 'Latin', 'Acoustic',
    'Live', 'Gaming', 'Movie', 'Podcast', 'Bass Reducer', 'Midnight',
    'Small Spkrs', 'Loudness',
  };

  void _showList(BuildContext context) {
    final controller = context.read<AudioController>();
    final presets = controller.presets.keys.toList();
    final selected = controller.currentPreset;
    final theme = controller.currentEffectiveTheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('APPLY PRESET', style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary, letterSpacing: 1)),
              IconButton(
                icon: Icon(LucideIcons.listMusic, size: 18, color: theme.secondary),
                onPressed: () { Navigator.pop(ctx); },
              ),
            ]),
          ),
          Flexible(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shrinkWrap: true,
              itemCount: presets.length,
              itemBuilder: (_, i) {
                final name = presets[i];
                final sel = selected == name;
                return ListTile(
                  dense: true,
                  title: Text(name, style: GlassTextStyles.bodyMedium.copyWith(color: sel ? theme.secondary : GlassColors.textPrimary, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Text(
                    AudioController.descriptionFor(name),
                    style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 11),
                  ),
                  leading: sel ? Icon(LucideIcons.check, color: theme.secondary, size: 18) : const SizedBox(width: 18),
                  trailing: name != 'Custom' && !_builtIns.contains(name)
                      ? IconButton(icon: const Icon(LucideIcons.x, size: 16, color: GlassColors.accentPink), onPressed: () { controller.deleteCustomPreset(name); Navigator.pop(ctx); })
                      : null,
                  onTap: () { controller.applyPreset(name); Navigator.pop(ctx); },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    return InkWell(
      onTap: () => _showList(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.primary.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          Icon(LucideIcons.listMusic, size: 16, color: theme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              controller.currentPreset,
              overflow: TextOverflow.ellipsis,
              style: GlassTextStyles.bodyMedium.copyWith(color: theme.secondary, fontWeight: FontWeight.bold),
            ),
          ),
          Icon(LucideIcons.chevronDown, size: 14, color: theme.secondary),
        ]),
      ),
    );
  }
}

class _EqToggleWidget extends StatelessWidget {
  const _EqToggleWidget();
  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    return Switch.adaptive(
      value: controller.eqEnabled,
      onChanged: (val) => controller.setEqEnabled(val),
      activeThumbColor: theme.secondary,
      activeTrackColor: theme.secondary.withValues(alpha: 0.3),
    );
  }
}

class _MiniEffects extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    return Row(
      children: [
        Expanded(child: _MiniKnob(label: 'BASS', value: controller.bassBoostStrength, color: theme.primary, enabled: controller.eqEnabled, onChanged: (v) => controller.setBassBoostStrength(v))),
        Expanded(child: _MiniKnob(label: '3D', value: controller.virtualizerStrength, color: theme.secondary, enabled: controller.eqEnabled, onChanged: (v) => controller.setVirtualizerStrength(v))),
        Expanded(child: _MiniKnob(label: 'LOUD', value: controller.loudnessStrength, color: theme.tertiary, enabled: controller.eqEnabled, onChanged: (v) => controller.setLoudnessStrength(v))),
      ],
    );
  }
}

class _MiniKnob extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final bool enabled;
  final ValueChanged<double> onChanged;
  const _MiniKnob({required this.label, required this.value, required this.color, required this.enabled, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: GlassTextStyles.labelSmall.copyWith(fontSize: 9, color: enabled ? GlassColors.textSecondary : GlassColors.textMuted)),
        const SizedBox(height: 4),
        SliderTheme(
          data: Theme.of(context).sliderTheme.copyWith(
            activeTrackColor: enabled ? color : GlassColors.glassBorder,
            thumbColor: GlassColors.textPrimary,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.0),
            trackHeight: 2.5,
          ),
          child: Slider(value: value, onChanged: enabled ? onChanged : null),
        ),
        Text(
          '${(value * 100).toInt()}%',
          style: GlassTextStyles.bodySmall.copyWith(
            fontWeight: FontWeight.bold,
            color: enabled ? color : GlassColors.textMuted,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}
