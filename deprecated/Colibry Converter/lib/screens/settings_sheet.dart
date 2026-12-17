import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';
import '../../models/audio_format.dart';
import '../../providers/converter_provider.dart';
import '../../services/settings_service.dart';
import 'widgets/glass_card.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final converter = context.watch<ConverterProvider>();
    final theme = ZenithTheme.of(context);
    final mq = MediaQuery.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colors.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + mq.viewInsets.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(
                      LucideIcons.settings,
                      size: 18,
                      color: theme.colors.secondary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'SETTINGS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theme.colors.secondary,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        LucideIcons.x,
                        size: 18,
                        color: theme.colors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _SectionLabel('THEME', theme),
                const SizedBox(height: 8),
                _ThemeSelector(settings: settings, theme: theme),
                const SizedBox(height: 20),
                _SectionLabel('OUTPUT FORMAT', theme),
                const SizedBox(height: 8),
                _FormatSelector(
                  settings: settings,
                  theme: theme,
                  capabilities: converter.formatCapabilities,
                ),
                const SizedBox(height: 20),
                _SectionLabel('OUTPUT FOLDER', theme),
                const SizedBox(height: 8),
                _FolderSelector(settings: settings, theme: theme),
                const SizedBox(height: 20),
                _SectionLabel('CONCURRENT DOWNLOADS', theme),
                const SizedBox(height: 8),
                _ConcurrentSelector(settings: settings, theme: theme),
                const SizedBox(height: 20),
                _SectionLabel('DEFAULT QUALITY', theme),
                const SizedBox(height: 8),
                _QualitySelector(settings: settings, theme: theme),
                const SizedBox(height: 20),
                _SectionLabel('QUEUE', theme),
                const SizedBox(height: 8),
                _ToggleRow(
                  label: 'Auto-clear completed',
                  subtitle: 'Remove finished jobs from the queue',
                  value: settings.autoClearCompleted,
                  onChanged: (v) => settings.setAutoClearCompleted(v),
                  theme: theme,
                ),
                const SizedBox(height: 10),
                _ToggleRow(
                  label: 'Notifications',
                  subtitle: 'Show conversion completion alerts',
                  value: settings.notifications,
                  onChanged: (v) => settings.setNotifications(v),
                  theme: theme,
                ),
                const SizedBox(height: 20),
                _SectionLabel('ABOUT', theme),
                const SizedBox(height: 8),
                const _AboutSection(),
                const SizedBox(height: 12),
                _SupportButton(theme: theme),
                const SizedBox(height: 8),
                _LegalButton(
                  theme: theme,
                  label: 'Privacy Policy',
                  icon: LucideIcons.shield,
                  document: ZenithLegalDocument.privacy,
                ),
                const SizedBox(height: 8),
                _LegalButton(
                  theme: theme,
                  label: 'Terms of Use',
                  icon: LucideIcons.fileText,
                  document: ZenithLegalDocument.terms,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'DONE',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: GlassColors.textPrimary,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SupportButton extends StatelessWidget {
  final ZenithTheme theme;

  const _SupportButton({required this.theme});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => ZenithSupportSheet.show(
          context,
          profile: ZenithSupportProfiles.converter,
        ),
        icon: const Icon(LucideIcons.messageCircle, size: 16),
        label: const Text('Help & Feedback'),
      ),
    );
  }
}

class _LegalButton extends StatelessWidget {
  final ZenithTheme theme;
  final String label;
  final IconData icon;
  final ZenithLegalDocument document;

  const _LegalButton({
    required this.theme,
    required this.label,
    required this.icon,
    required this.document,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => ZenithLegalDocumentScreen(
              profile: ZenithSupportProfiles.converter,
              document: document,
            ),
          ),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final ZenithTheme theme;
  const _SectionLabel(this.text, this.theme);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
        color: theme.colors.primary,
      ),
    );
  }
}

class _ThemeSelector extends StatelessWidget {
  final SettingsService settings;
  final ZenithTheme theme;
  const _ThemeSelector({required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 12,
      child: Column(
        children: zenithThemes.entries.map((entry) {
          final isSelected = settings.themeName == entry.key;
          final c = entry.value;
          return InkWell(
            onTap: () => settings.setThemeName(entry.key),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? c.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isSelected
                    ? Border.all(color: c.primary, width: 1)
                    : Border.all(color: Colors.transparent, width: 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: c.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: c.primary.withValues(alpha: 0.5),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: c.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: c.tertiary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.key,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: GlassColors.textPrimary,
                      ),
                    ),
                  ),
                  if (isSelected)
                    Icon(LucideIcons.check, size: 16, color: c.primary),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _FormatSelector extends StatelessWidget {
  final SettingsService settings;
  final ZenithTheme theme;
  final AudioFormatCapabilities capabilities;
  const _FormatSelector({
    required this.settings,
    required this.theme,
    required this.capabilities,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(8),
      borderRadius: 12,
      child: Column(
        children: [
          for (final profile in audioFormatProfiles)
            _FormatRow(
              format: profile.format,
              capability: capabilities.supportFor(profile.format),
              isSelected: settings.format == profile.format,
              theme: theme,
              onTap: () {
                final capability = capabilities.supportFor(profile.format);
                if (capability.isAvailable) {
                  settings.setFormat(profile.format);
                }
              },
            ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: GlassColors.glassWhite.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: GlassColors.glassBorder.withValues(alpha: 0.4),
                width: 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.info, size: 12, color: GlassColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    capabilities.known
                        ? 'Availability comes from a live MediaCodec and bundled '
                              'FFmpeg encoder/muxer probe. Unsupported formats stay '
                              'disabled.'
                        : 'Checking MediaCodec and bundled FFmpeg encoder/muxer '
                              'support. Formats are enabled only after the probe.',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: GlassColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatRow extends StatelessWidget {
  final AudioFormat format;
  final AudioFormatCapability capability;
  final bool isSelected;
  final ZenithTheme theme;
  final VoidCallback onTap;
  const _FormatRow({
    required this.format,
    required this.capability,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = !capability.isAvailable;
    final iconColor = disabled
        ? GlassColors.textMuted.withValues(alpha: 0.5)
        : (isSelected ? theme.colors.primary : GlassColors.textMuted);
    final textColor = disabled
        ? GlassColors.textMuted.withValues(alpha: 0.6)
        : (isSelected ? GlassColors.textPrimary : GlassColors.textSecondary);
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colors.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSelected
              ? Border.all(color: theme.colors.primary, width: 1)
              : Border.all(color: Colors.transparent, width: 1),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.fileAudio, size: 14, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    format.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                  if (disabled)
                    Text(
                      capability.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        height: 1.2,
                        color: GlassColors.textMuted.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
            if (disabled || capability.engineLabel.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: GlassColors.glassBorder.withValues(alpha: 0.5),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  disabled
                      ? (capability.availability == FormatAvailability.checking
                            ? 'CHECKING'
                            : 'UNAVAILABLE')
                      : capability.engineLabel,
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: GlassColors.textMuted,
                  ),
                ),
              ),
            if (isSelected && capability.isAvailable)
              Icon(LucideIcons.check, size: 14, color: theme.colors.primary),
          ],
        ),
      ),
    );
  }
}

class _FolderSelector extends StatelessWidget {
  final SettingsService settings;
  final ZenithTheme theme;
  const _FolderSelector({required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(8),
      borderRadius: 12,
      child: Column(
        children: settings.outputFolderOptions.map((f) {
          final isSelected = settings.outputFolder == f;
          return InkWell(
            onTap: () async {
              if (f == 'Custom') {
                final path = await _customOutputFolderDialog(
                  context,
                  settings.customOutputFolder,
                );
                if (path == null || path.trim().isEmpty) return;
                await settings.setCustomOutputFolder(path);
              }
              await settings.setOutputFolder(f);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.colors.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isSelected
                    ? Border.all(color: theme.colors.primary, width: 1)
                    : Border.all(color: Colors.transparent, width: 1),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.folder,
                    size: 14,
                    color: isSelected
                        ? theme.colors.primary
                        : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      f,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? GlassColors.textPrimary
                            : GlassColors.textSecondary,
                      ),
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      LucideIcons.check,
                      size: 14,
                      color: theme.colors.primary,
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

Future<String?> _customOutputFolderDialog(
  BuildContext context,
  String currentPath,
) {
  final controller = TextEditingController(text: currentPath);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Custom output folder'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'App-private path under the app documents folder',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('Use folder'),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

class _ConcurrentSelector extends StatelessWidget {
  final SettingsService settings;
  final ZenithTheme theme;
  const _ConcurrentSelector({required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(8),
      borderRadius: 12,
      child: Row(
        children: List.generate(4, (i) {
          final count = i + 1;
          final isSelected = settings.concurrentDownloads == count;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                onTap: () => settings.setConcurrentDownloads(count),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colors.primary
                        : GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: isSelected
                        ? null
                        : Border.all(
                            color: GlassColors.glassBorder,
                            width: 0.5,
                          ),
                  ),
                  child: Center(
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? GlassColors.textPrimary
                            : GlassColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _QualitySelector extends StatelessWidget {
  final SettingsService settings;
  final ZenithTheme theme;
  const _QualitySelector({required this.settings, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: settings.qualityOptions.map((q) {
        final isSelected = settings.defaultQuality == q;
        return InkWell(
          onTap: () => settings.setDefaultQuality(q),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colors.primary.withValues(alpha: 0.2)
                  : GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? theme.colors.primary
                    : GlassColors.glassBorder,
                width: 1,
              ),
            ),
            child: Text(
              q,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? theme.colors.primary
                    : GlassColors.textSecondary,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final ZenithTheme theme;
  const _ToggleRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 12,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: GlassColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.colors.secondary,
          ),
        ],
      ),
    );
  }
}

class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 12,
      child: const Column(
        children: [
          _AboutRow('App', 'Converter'),
          _AboutRow('Version', '0.95 Beta'),
          _AboutRow('Design', 'Colibry UI'),
          _AboutRow('Engine', 'youtubedl-android + MediaCodec + FFmpeg'),
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  final String label;
  final String value;
  const _AboutRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: GlassColors.textMuted,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: GlassColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
