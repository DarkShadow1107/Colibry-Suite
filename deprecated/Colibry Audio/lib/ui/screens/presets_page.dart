import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';

class PresetsPage extends StatelessWidget {
  const PresetsPage({super.key});

  static const Set<String> _builtIn = {
    'Flat', 'Bass Boost', 'Treble Boost', 'Powerful', 'Vocal Boost', 'Electronic',
    'Rock', 'Pop', 'Jazz', 'Classical', 'Hip Hop', 'R&B', 'Latin', 'Acoustic',
    'Live', 'Gaming', 'Movie', 'Podcast', 'Bass Reducer', 'Midnight',
    'Small Spkrs', 'Loudness',
  };

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    final presetNames = controller.presets.keys.toList();
    final builtIns = presetNames.where((n) => _builtIn.contains(n)).toList();
    final customs = presetNames.where((n) => !_builtIn.contains(n)).toList();
    final activePreset = controller.currentPreset;
    final activeGains = controller.bandGains.where((g) => g != 0).length;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SectionHeader(
          title: 'Currently active',
          icon: LucideIcons.music,
          accentColor: theme.secondary,
        ),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                  color: theme.secondary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.secondary.withValues(alpha: 0.45), width: 0.6),
                ),
                child: Icon(LucideIcons.checkCircle2, size: 18, color: theme.secondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            activePreset,
                            overflow: TextOverflow.ellipsis,
                            style: GlassTextStyles.bodyLarge.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _ActiveBadge(color: theme.secondary),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$activeGains ${activeGains == 1 ? 'band' : 'bands'} adjusted · ${AudioController.descriptionFor(activePreset)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(
          title: 'Custom presets',
          icon: LucideIcons.bookmark,
          subtitle: customs.isEmpty ? 'Save your favorite curves' : null,
          accentColor: theme.secondary,
        ),
        GlassContainer(
          padding: const EdgeInsets.all(8),
          child: customs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text('No custom presets yet.\nTap + to save the current EQ as a new preset.',
                        textAlign: TextAlign.center, style: GlassTextStyles.bodySmall),
                  ),
                )
              : Column(
                  children: customs
                      .map((n) => _PresetRow(name: n, isCustom: true))
                      .toList(),
                ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showSavePresetDialog(context, controller),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Save current as preset'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                    foregroundColor: GlassColors.textPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(
          title: 'Built-in presets',
          subtitle: '${builtIns.length} curated curves',
          icon: LucideIcons.library,
          accentColor: theme.secondary,
        ),
        GlassContainer(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: builtIns.map((n) => _PresetRow(name: n, isCustom: false)).toList(),
          ),
        ),
      ],
    );
  }

  void _showSavePresetDialog(BuildContext context, AudioController controller) {
    final c = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          width: 320,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('SAVE CUSTOM PRESET',
                  style: GlassTextStyles.titleSmall.copyWith(color: GlassColors.accentCyan),
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(
                controller: c,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (val) {
                  final n = val.trim();
                  if (n.isNotEmpty) {
                    controller.saveCustomPreset(n);
                    Navigator.pop(ctx);
                  }
                },
                style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Preset Name...',
                  hintStyle: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textMuted),
                  filled: true, fillColor: GlassColors.glassWhite,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.glassBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.accentCyan)),
                ),
              ),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textMuted))),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    final n = c.text.trim();
                    if (n.isNotEmpty) {
                      controller.saveCustomPreset(n);
                      Navigator.pop(ctx);
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: GlassColors.accentPurple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: Text('SAVE', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.bold)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  final Color color;
  const _ActiveBadge({required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 0.6),
      ),
      child: Text(
        'ACTIVE',
        style: GlassTextStyles.labelSmall.copyWith(color: color, fontSize: 8, letterSpacing: 0.8),
      ),
    );
  }
}

class _PresetRow extends StatefulWidget {
  final String name;
  final bool isCustom;
  const _PresetRow({required this.name, required this.isCustom});

  @override
  State<_PresetRow> createState() => _PresetRowState();
}

class _PresetRowState extends State<_PresetRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    final selected = controller.currentPreset == widget.name;

    return InkWell(
      onTap: () => controller.applyPreset(widget.name),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? theme.secondary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? theme.secondary.withValues(alpha: 0.5) : Colors.transparent, width: 0.6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  selected ? LucideIcons.checkCircle2 : LucideIcons.circleDot,
                  size: 16,
                  color: selected ? theme.secondary : GlassColors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.name,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: selected ? theme.secondary : GlassColors.textPrimary,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
                if (selected) _ActiveBadge(color: theme.secondary),
                IconButton(
                  icon: Icon(
                    _expanded ? LucideIcons.chevronUp : LucideIcons.info,
                    size: 14,
                    color: _expanded ? theme.secondary : GlassColors.textMuted,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: _expanded ? 'Hide description' : 'Show description',
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
                if (widget.isCustom) ...[
                  IconButton(
                    icon: const Icon(LucideIcons.copy, size: 14, color: GlassColors.textMuted),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Duplicate',
                    onPressed: () => _showDuplicateDialog(context, controller),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.edit3, size: 14, color: GlassColors.textMuted),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Rename',
                    onPressed: () => _showRenameDialog(context, controller),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2, size: 14, color: GlassColors.accentPink),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Delete',
                    onPressed: () => _confirmDelete(context, controller),
                  ),
                ],
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(26, 4, 4, 4),
                      child: Text(
                        AudioController.descriptionFor(widget.name),
                        style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, height: 1.35),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context, AudioController controller) {
    final c = TextEditingController(text: widget.name);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          width: 320,
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('RENAME PRESET', style: GlassTextStyles.titleSmall.copyWith(color: GlassColors.accentCyan), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(
              controller: c, autofocus: true,
              style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary),
              decoration: InputDecoration(
                filled: true, fillColor: GlassColors.glassWhite,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.glassBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.accentCyan)),
              ),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textMuted))),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  final n = c.text.trim();
                  if (n.isNotEmpty && n != widget.name) {
                    controller.renameCustomPreset(widget.name, n);
                  }
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: GlassColors.accentPurple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text('RENAME', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.bold)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  void _showDuplicateDialog(BuildContext context, AudioController controller) {
    final c = TextEditingController(text: '${widget.name} Copy');
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          width: 320,
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('DUPLICATE PRESET', style: GlassTextStyles.titleSmall.copyWith(color: GlassColors.accentCyan), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(
              controller: c, autofocus: true,
              style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary),
              decoration: InputDecoration(
                filled: true, fillColor: GlassColors.glassWhite,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.glassBorder)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: GlassColors.accentCyan)),
              ),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textMuted))),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  final n = c.text.trim();
                  if (n.isNotEmpty && n != widget.name) {
                    controller.duplicatePreset(widget.name, n);
                  }
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: GlassColors.accentPurple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text('DUPLICATE', style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.bold)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, AudioController controller) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Delete "${widget.name}"?', style: GlassTextStyles.titleSmall),
        content: Text('This cannot be undone.', style: GlassTextStyles.bodyMedium),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted))),
          TextButton(
            onPressed: () { controller.deleteCustomPreset(widget.name); Navigator.pop(ctx); },
            child: Text('DELETE', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.accentPink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
