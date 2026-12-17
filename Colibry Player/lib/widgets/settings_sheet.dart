import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:zenith_ui/support.dart';

import '../models/app_settings.dart';
import '../models/zenith_track.dart';
import '../services/library_service.dart';
import '../services/notification_service.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../services/spectrum_engine.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.settingsService,
    required this.player,
    required this.library,
    required this.engine,
    required this.onThemeChanged,
  });

  final SettingsService settingsService;
  final PlayerService player;
  final LibraryService library;
  final SpectrumEngine engine;
  final ValueChanged<int> onThemeChanged;

  AppSettings get settings => settingsService.settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settingsService,
      builder: (context, _) {
        final theme = Theme.of(context);
        final secondary = theme.colorScheme.secondary;

        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: GlassColors.backgroundCard,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: ListView(
                controller: scrollController,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _sh('THEME', LucideIcons.palette, secondary),
                  const SizedBox(height: 8),
                  _ThemePicker(settings: settings, onChanged: onThemeChanged),
                  const SizedBox(height: 18),
                  _Section(
                    title: 'Playback',
                    icon: LucideIcons.volume2,
                    children: [
                      _slider(
                        'Volume',
                        settings.volume,
                        0,
                        1,
                        '${(settings.volume * 100).round()}%',
                      ),
                      _slider(
                        'Speed',
                        settings.speed,
                        0.5,
                        2.0,
                        '${settings.speed.toStringAsFixed(2)}x',
                      ),
                      _seg<LoopModeOption>(
                        'Loop mode',
                        settings.loopMode,
                        LoopModeOption.values,
                        (m) => switch (m) {
                          LoopModeOption.off => 'Off',
                          LoopModeOption.all => 'All',
                          LoopModeOption.one => 'One',
                        },
                      ),
                      _segBool('Shuffle on start', settings.shuffleEnabled),
                      _segBool('Show video', settings.showVideo),
                      _segBool('Auto-play similar', settings.autoPlaySimilar),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Spectrum',
                    icon: LucideIcons.equal,
                    children: [
                      _seg<SpectrumStyle>(
                        'Style',
                        settings.spectrumStyle,
                        SpectrumStyle.values,
                        (s) => s.name,
                      ),
                      _slider(
                        'Bands',
                        settings.spectrumBars.toDouble(),
                        10,
                        160,
                        '${settings.spectrumBars}',
                      ),
                      _slider(
                        'Smoothing',
                        settings.spectrumSmoothing,
                        0,
                        0.95,
                        settings.spectrumSmoothing.toStringAsFixed(2),
                      ),
                      _slider(
                        'Sensitivity',
                        settings.spectrumSensitivity,
                        0.3,
                        2.5,
                        settings.spectrumSensitivity.toStringAsFixed(2),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Equalizer',
                    icon: LucideIcons.sliders,
                    children: [
                      _segBool('Enable equalizer', settings.equalizerEnabled),
                      _EqualizerPresetsTile(
                        settings: settings,
                        settingsService: settingsService,
                        player: player,
                      ),
                      _EqualizerBandSliders(
                        settings: settings,
                        settingsService: settingsService,
                        player: player,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Audio effects',
                    icon: LucideIcons.wand2,
                    children: [
                      _slider(
                        'Bass boost',
                        settings.bassBoost,
                        0,
                        12,
                        '${settings.bassBoost.toStringAsFixed(1)} dB',
                      ),
                      _slider(
                        'Virtualizer',
                        settings.virtualizer,
                        0,
                        1,
                        '${(settings.virtualizer * 100).round()}%',
                      ),
                      _segBool('Reverb', settings.reverbEnabled),
                      if (settings.reverbEnabled)
                        _slider(
                          'Reverb amount',
                          settings.reverbAmount,
                          0,
                          1,
                          '${(settings.reverbAmount * 100).round()}%',
                        ),
                      _segBool('Echo', settings.echoEnabled),
                      if (settings.echoEnabled)
                        _slider(
                          'Echo amount',
                          settings.echoAmount,
                          0,
                          1,
                          '${(settings.echoAmount * 100).round()}%',
                        ),
                      _segBool('Normalization', settings.normalization),
                      _slider(
                        'Loudness enhancer',
                        settings.loudnessEnhancer,
                        0,
                        1,
                        '${(settings.loudnessEnhancer * 100).round()}%',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'ReplayGain',
                    icon: LucideIcons.activity,
                    children: [
                      _seg<ReplayGainMode>(
                        'Mode',
                        settings.replayGainMode,
                        ReplayGainMode.values,
                        (m) => switch (m) {
                          ReplayGainMode.off => 'Off',
                          ReplayGainMode.track => 'Track',
                          ReplayGainMode.album => 'Album',
                        },
                      ),
                      _slider(
                        'Preamp',
                        settings.replayGainPreamp,
                        -12,
                        12,
                        '${settings.replayGainPreamp.toStringAsFixed(1)} dB',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Sleep timer',
                    icon: LucideIcons.moon,
                    children: [
                      _SleepTimerTile(
                        settings: settings,
                        settingsService: settingsService,
                        player: player,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Behavior',
                    icon: LucideIcons.shield,
                    children: [
                      _segBool('Persist library', settings.persistLibrary),
                      _segBool('Gapless playback', settings.gaplessPlayback),
                      _segBool('Crossfade', settings.crossfade),
                      if (settings.crossfade)
                        _slider(
                          'Crossfade duration',
                          settings.crossfadeDurationMs.toDouble(),
                          200,
                          8000,
                          '${(settings.crossfadeDurationMs / 1000).toStringAsFixed(1)} s',
                        ),
                      _segBool('Show lyrics', settings.showLyrics),
                      _segBool(
                        'Show notification metadata',
                        settings.showNotificationMetadata,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Library',
                    icon: LucideIcons.listMusic,
                    children: [
                      _act(
                        'Refresh metadata',
                        LucideIcons.arrowLeft,
                        false,
                        refresh: true,
                      ),
                      _act(
                        'Clear all tracks',
                        LucideIcons.x,
                        true,
                        clear: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Privacy',
                    icon: LucideIcons.shield,
                    children: [
                      _act(
                        'Privacy Policy',
                        LucideIcons.shield,
                        false,
                        privacy: true,
                      ),
                      _act(
                        'Terms of Use',
                        LucideIcons.fileText,
                        false,
                        terms: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'About',
                    icon: LucideIcons.check,
                    children: [
                      _info(
                        'Engine',
                        'libmpv via media_kit',
                        LucideIcons.check,
                      ),
                      _info(
                        'Formats',
                        'Audio + video, all formats',
                        LucideIcons.music,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Section(
                    title: 'Help & legal',
                    icon: LucideIcons.lifeBuoy,
                    children: [
                      _ActionTile(
                        label: 'Help & Feedback',
                        icon: LucideIcons.messageCircle,
                        destructive: false,
                        settings: settings,
                        settingsService: settingsService,
                        player: player,
                        library: library,
                        support: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const _Footer(),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sh(String label, IconData icon, Color color) => Row(
    children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 10),
      Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    ],
  );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    String display,
  ) {
    return _SliderTile(
      label: label,
      value: value,
      min: min,
      max: max,
      display: display,
      settings: settings,
      settingsService: settingsService,
      player: player,
      engine: engine,
    );
  }

  Widget _seg<T>(
    String label,
    T value,
    List<T> options,
    String Function(T) labelOf,
  ) {
    return _SegmentTile<T>(
      label: label,
      value: value,
      options: options,
      labelOf: labelOf,
      settings: settings,
      settingsService: settingsService,
      engine: engine,
      player: player,
    );
  }

  Widget _segBool(String label, bool value) {
    return _SegmentBoolTile(
      label: label,
      value: value,
      settings: settings,
      settingsService: settingsService,
      player: player,
      library: library,
    );
  }

  Widget _act(
    String label,
    IconData icon,
    bool destructive, {
    bool refresh = false,
    bool clear = false,
    bool privacy = false,
    bool terms = false,
  }) {
    return _ActionTile(
      label: label,
      icon: icon,
      destructive: destructive,
      settings: settings,
      settingsService: settingsService,
      player: player,
      library: library,
      refresh: refresh,
      clear: clear,
      privacy: privacy,
      terms: terms,
    );
  }

  Widget _info(String label, String value, IconData icon) {
    return _InfoTile(label: label, value: value, icon: icon);
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.settings, required this.onChanged});
  final AppSettings settings;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(ZenithThemeColors.builtIn.length, (i) {
        final t = ZenithThemeColors.builtIn[i];
        final selected = i == settings.themeIndex;
        final grad = t.gradientAllAccents();
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onChanged(i);
          },
          child: Container(
            width: (MediaQuery.of(context).size.width - 70) / 2,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: selected
                  ? t.primary.withValues(alpha: 0.18)
                  : GlassColors.glassWhite,
              border: Border.all(
                color: selected
                    ? t.primary.withValues(alpha: 0.5)
                    : GlassColors.glassBorder,
                width: selected ? 1.2 : 0.5,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: grad == null ? t.backgroundCard : null,
                    gradient: grad,
                  ),
                  child: grad == null
                      ? Center(
                          child: Text(
                            'N',
                            style: TextStyle(
                              color: t.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ZenithThemeColors.themeNames[i],
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : GlassColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (selected)
                  Icon(LucideIcons.check, size: 16, color: t.secondary),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();
  @override
  Widget build(BuildContext context) => Center(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 14, height: 1, color: GlassColors.glassBorder),
        const SizedBox(width: 10),
        Text(
          'Player  ·  v0.95 Beta',
          style: TextStyle(
            color: GlassColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        Container(width: 14, height: 1, color: GlassColors.glassBorder),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.secondary),
              const SizedBox(width: 10),
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _SliderTile extends StatefulWidget {
  const _SliderTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.settings,
    required this.settingsService,
    required this.player,
    required this.engine,
  });
  final String label, display;
  final double value, min, max;
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  final SpectrumEngine engine;
  @override
  State<_SliderTile> createState() => _SliderTileState();
}

class _SliderTileState extends State<_SliderTile> {
  late double _val = widget.value;
  @override
  void didUpdateWidget(covariant _SliderTile old) {
    super.didUpdateWidget(old);
    _val = widget.value;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final label = widget.label;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Slider(
              value: _val.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              activeColor: t.colorScheme.secondary,
              onChanged: (v) => setState(() => _val = v),
              onChangeEnd: _commit,
            ),
          ),
          SizedBox(
            width: 60,
            child: Text(
              widget.display,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _commit(double v) async {
    final label = widget.label.toLowerCase();
    if (label == 'volume') {
      await widget.settingsService.update((s) {
        s.volume = v;
        return s;
      });
      await widget.player.setVolume(v);
    } else if (label == 'speed') {
      await widget.settingsService.update((s) {
        s.speed = v;
        return s;
      });
      await widget.player.setSpeed(v);
    } else if (label == 'bands') {
      final c = v.round().clamp(10, 160);
      await widget.settingsService.update((s) {
        s.spectrumBars = c;
        return s;
      });
      widget.engine.barCount = c;
    } else if (label == 'smoothing') {
      await widget.settingsService.update((s) {
        s.spectrumSmoothing = v;
        return s;
      });
      widget.engine.smoothing = v;
    } else if (label == 'sensitivity') {
      await widget.settingsService.update((s) {
        s.spectrumSensitivity = v;
        return s;
      });
      widget.engine.sensitivity = v;
    } else if (label == 'bass boost') {
      await widget.settingsService.update((s) {
        s.bassBoost = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'virtualizer') {
      await widget.settingsService.update((s) {
        s.virtualizer = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'reverb amount') {
      await widget.settingsService.update((s) {
        s.reverbAmount = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'echo amount') {
      await widget.settingsService.update((s) {
        s.echoAmount = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'loudness enhancer') {
      await widget.settingsService.update((s) {
        s.loudnessEnhancer = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'preamp') {
      await widget.settingsService.update((s) {
        s.replayGainPreamp = v;
        return s;
      });
      await widget.player.applyAudioEffects(widget.settingsService.settings);
    } else if (label == 'crossfade duration') {
      await widget.settingsService.update((s) {
        s.crossfadeDurationMs = v.round();
        return s;
      });
    }
  }
}

class _SegmentTile<T> extends StatelessWidget {
  const _SegmentTile({
    required this.label,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.settings,
    required this.settingsService,
    required this.engine,
    required this.player,
  });
  final String label;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final AppSettings settings;
  final SettingsService settingsService;
  final SpectrumEngine engine;
  final PlayerService player;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((opt) {
              final sel = opt == value;
              return GestureDetector(
                onTap: () async {
                  HapticFeedback.selectionClick();
                  if (opt is SpectrumStyle) {
                    await settingsService.update((s) {
                      s.spectrumStyle = opt;
                      return s;
                    });
                    engine.style = opt;
                  } else if (opt is LoopModeOption) {
                    await settingsService.update((s) {
                      s.loopMode = opt;
                      return s;
                    });
                    await player.setLoopMode(opt);
                  } else if (opt is ReplayGainMode) {
                    await settingsService.update((s) {
                      s.replayGainMode = opt;
                      return s;
                    });
                    await player.applyAudioEffects(settingsService.settings);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: sel
                        ? theme.colorScheme.secondary.withValues(alpha: 0.22)
                        : GlassColors.glassWhite,
                    border: Border.all(
                      color: sel
                          ? theme.colorScheme.secondary
                          : GlassColors.glassBorder,
                    ),
                  ),
                  child: Text(
                    labelOf(opt),
                    style: TextStyle(
                      color: sel ? Colors.white : GlassColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SegmentBoolTile extends StatelessWidget {
  const _SegmentBoolTile({
    required this.label,
    required this.value,
    required this.settings,
    required this.settingsService,
    required this.player,
    required this.library,
  });
  final String label;
  final bool value;
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  final LibraryService library;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: theme.colorScheme.secondary,
            onChanged: (v) async {
              HapticFeedback.selectionClick();
              final lw = label.toLowerCase();
              if (lw == 'show video') {
                await settingsService.update((s) {
                  s.showVideo = v;
                  return s;
                });
              } else if (lw == 'persist library') {
                library.setPersistenceEnabled(v);
                await settingsService.update((s) {
                  s.persistLibrary = v;
                  return s;
                });
                if (!v) {
                  library.clear();
                } else {
                  await library.persist();
                }
              } else if (lw == 'shuffle on start') {
                await settingsService.update((s) {
                  s.shuffleEnabled = v;
                  return s;
                });
                await player.setShuffleEnabled(v);
              } else if (lw == 'auto-play similar') {
                await settingsService.update((s) {
                  s.autoPlaySimilar = v;
                  return s;
                });
              } else if (lw == 'enable equalizer') {
                await settingsService.update((s) {
                  s.equalizerEnabled = v;
                  return s;
                });
                await player.applyAudioEffects(settingsService.settings);
              } else if (lw == 'reverb') {
                await settingsService.update((s) {
                  s.reverbEnabled = v;
                  return s;
                });
                await player.applyAudioEffects(settingsService.settings);
              } else if (lw == 'echo') {
                await settingsService.update((s) {
                  s.echoEnabled = v;
                  return s;
                });
                await player.applyAudioEffects(settingsService.settings);
              } else if (lw == 'normalization') {
                await settingsService.update((s) {
                  s.normalization = v;
                  return s;
                });
                await player.applyAudioEffects(settingsService.settings);
              } else if (lw == 'gapless playback') {
                await settingsService.update((s) {
                  s.gaplessPlayback = v;
                  return s;
                });
                await player.applySettings(settingsService.settings);
              } else if (lw == 'crossfade') {
                await settingsService.update((s) {
                  s.crossfade = v;
                  return s;
                });
              } else if (lw == 'show lyrics') {
                await settingsService.update((s) {
                  s.showLyrics = v;
                  return s;
                });
              } else if (lw == 'show notification metadata') {
                await settingsService.update((s) {
                  s.showNotificationMetadata = v;
                  return s;
                });
                NotificationService.configure(showMetadata: v);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _EqualizerPresetsTile extends StatelessWidget {
  const _EqualizerPresetsTile({
    required this.settings,
    required this.settingsService,
    required this.player,
  });
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Preset',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: EqualizerPreset.values.map((p) {
              final sel = p == settings.equalizerPreset;
              return GestureDetector(
                onTap: () async {
                  HapticFeedback.selectionClick();
                  final gains =
                      EqualizerPresets.gains[p] ?? List<double>.filled(10, 0);
                  await settingsService.update((s) {
                    s.equalizerPreset = p;
                    s.equalizerGains = List<double>.from(gains);
                    return s;
                  });
                  await player.applyAudioEffects(settingsService.settings);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: sel
                        ? theme.colorScheme.secondary.withValues(alpha: 0.22)
                        : GlassColors.glassWhite,
                    border: Border.all(
                      color: sel
                          ? theme.colorScheme.secondary
                          : GlassColors.glassBorder,
                    ),
                  ),
                  child: Text(
                    EqualizerPresets.names[p] ?? 'Custom',
                    style: TextStyle(
                      color: sel ? Colors.white : GlassColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _EqualizerBandSliders extends StatefulWidget {
  const _EqualizerBandSliders({
    required this.settings,
    required this.settingsService,
    required this.player,
  });
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  @override
  State<_EqualizerBandSliders> createState() => _EqualizerBandSlidersState();
}

class _EqualizerBandSlidersState extends State<_EqualizerBandSliders> {
  late List<double> _gains = List<double>.from(widget.settings.equalizerGains);

  @override
  void didUpdateWidget(covariant _EqualizerBandSliders old) {
    super.didUpdateWidget(old);
    if (old.settings.equalizerGains != widget.settings.equalizerGains) {
      _gains = List<double>.from(widget.settings.equalizerGains);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Bands',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Text(
                '${_gains.where((g) => g.abs() > 0.05).length} active',
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(10, (i) {
                return Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: _gains[i].clamp(-12.0, 12.0),
                              min: -12.0,
                              max: 12.0,
                              activeColor: theme.colorScheme.secondary,
                              onChanged: (v) => setState(() => _gains[i] = v),
                              onChangeEnd: (v) async {
                                await widget.settingsService.update((s) {
                                  s.equalizerGains = List<double>.from(_gains);
                                  s.equalizerPreset = EqualizerPreset.user;
                                  return s;
                                });
                                await widget.player.applyAudioEffects(
                                  widget.settingsService.settings,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        EqualizerPresets.centerFreqs[i] >= 1000
                            ? '${(EqualizerPresets.centerFreqs[i] / 1000).toStringAsFixed(0)}k'
                            : '${EqualizerPresets.centerFreqs[i]}',
                        style: const TextStyle(
                          color: GlassColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _gains[i].toStringAsFixed(1),
                        style: TextStyle(
                          color: _gains[i].abs() > 0.05
                              ? theme.colorScheme.secondary
                              : GlassColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _SleepTimerTile extends StatefulWidget {
  const _SleepTimerTile({
    required this.settings,
    required this.settingsService,
    required this.player,
  });
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  @override
  State<_SleepTimerTile> createState() => _SleepTimerTileState();
}

class _SleepTimerTileState extends State<_SleepTimerTile> {
  @override
  void initState() {
    super.initState();
    widget.player.sleepTimer.addListener(_onTick);
  }

  @override
  void dispose() {
    widget.player.sleepTimer.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.player.sleepTimer.isActive;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isActive
                      ? 'Sleeping in ${widget.player.sleepTimer.formatRemaining()}'
                      : 'No sleep timer',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (isActive)
                TextButton(
                  onPressed: () async {
                    widget.player.clearSleepTimer();
                    await widget.settingsService.update((s) {
                      s.sleepTimerMinutes = 0;
                      return s;
                    });
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: GlassColors.accentPink),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: const [0, 5, 10, 15, 30, 45, 60, 90].map((m) {
              return _SleepTimerButton(
                minutes: m,
                settings: widget.settings,
                settingsService: widget.settingsService,
                player: widget.player,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SleepTimerButton extends StatefulWidget {
  const _SleepTimerButton({
    required this.minutes,
    required this.settings,
    required this.settingsService,
    required this.player,
  });
  final int minutes;
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  @override
  State<_SleepTimerButton> createState() => _SleepTimerButtonState();
}

class _SleepTimerButtonState extends State<_SleepTimerButton> {
  @override
  void initState() {
    super.initState();
    widget.settingsService.addListener(_onChange);
  }

  @override
  void dispose() {
    widget.settingsService.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sel =
        widget.settingsService.settings.sleepTimerMinutes == widget.minutes;
    return GestureDetector(
      onTap: () async {
        HapticFeedback.selectionClick();
        await widget.settingsService.update((s) {
          s.sleepTimerMinutes = widget.minutes;
          return s;
        });
        if (widget.minutes > 0) {
          widget.player.setSleepTimer(
            widget.minutes,
            onExpire: () {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sleep timer ended - playback paused'),
                ),
              );
            },
          );
        } else {
          widget.player.clearSleepTimer();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: sel
              ? theme.colorScheme.secondary.withValues(alpha: 0.22)
              : GlassColors.glassWhite,
          border: Border.all(
            color: sel ? theme.colorScheme.secondary : GlassColors.glassBorder,
          ),
        ),
        child: Text(
          widget.minutes == 0 ? 'Off' : '${widget.minutes}m',
          style: TextStyle(
            color: sel ? Colors.white : GlassColors.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.label,
    required this.icon,
    this.destructive = false,
    required this.settings,
    required this.settingsService,
    required this.player,
    required this.library,
    this.refresh = false,
    this.clear = false,
    this.privacy = false,
    this.terms = false,
    this.support = false,
  });
  final String label;
  final IconData icon;
  final bool destructive;
  final AppSettings settings;
  final SettingsService settingsService;
  final PlayerService player;
  final LibraryService library;
  final bool refresh;
  final bool clear;
  final bool privacy;
  final bool terms;
  final bool support;
  @override
  Widget build(BuildContext context) {
    final color = destructive ? GlassColors.accentPink : Colors.white;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _handle(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronDown,
                color: Colors.white.withValues(alpha: 0.3),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handle(BuildContext context) async {
    if (refresh) {
      final messenger = ScaffoldMessenger.of(context);
      try {
        for (final t in library.tracks) {
          if (t.kind == MediaKind.unknown) {
            t.kind = ZenithTrack.detectKindFromExtension(t.extension);
          }
        }
        await library.refreshMetadata();
        library.requestRebuild();
        await library.persist();
        messenger.showSnackBar(
          const SnackBar(content: Text('Library refreshed.')),
        );
      } catch (error) {
        messenger.showSnackBar(SnackBar(content: Text('Failed: $error')));
      }
    } else if (clear) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: GlassColors.backgroundCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Clear all tracks?',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            'This will empty your library and stop playback.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.78)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: GlassColors.accentPink,
              ),
              child: const Text('Clear'),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        library.clear();
        await player.stop();
      }
    } else if (privacy) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const ZenithLegalDocumentScreen(
            profile: ZenithSupportProfiles.player,
            document: ZenithLegalDocument.privacy,
          ),
        ),
      );
    } else if (terms) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const ZenithLegalDocumentScreen(
            profile: ZenithSupportProfiles.player,
            document: ZenithLegalDocument.terms,
          ),
        ),
      );
    } else if (support) {
      ZenithSupportSheet.show(context, profile: ZenithSupportProfiles.player);
    }
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(color: GlassColors.textMuted, fontSize: 13),
        ),
      ],
    ),
  );
}

// Tiny Consumer shim so the sleep-timer chip rebuilds when the minutes value
// is changed elsewhere.
// (Now using StatefulWidget + listener pattern instead.)
