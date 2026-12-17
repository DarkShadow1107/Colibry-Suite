import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/notes_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/theme_selector_sheet.dart';

class SettingsSheet {
  static void show(BuildContext context) {
    final themeSettings = context.read<ThemeSettings>();
    final notesProvider = context.read<NotesProvider>();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ChangeNotifierProvider.value(
        value: themeSettings,
        child: _SettingsSheetContent(
          themeSettings: themeSettings,
          notesProvider: notesProvider,
        ),
      ),
    );
  }
}

class _SettingsSheetContent extends StatefulWidget {
  final ThemeSettings themeSettings;
  final NotesProvider notesProvider;

  const _SettingsSheetContent({
    required this.themeSettings,
    required this.notesProvider,
  });

  @override
  State<_SettingsSheetContent> createState() => _SettingsSheetContentState();
}

class _SettingsSheetContentState extends State<_SettingsSheetContent> {
  double _fontSize = 16.0;
  bool _autoSave = true;
  int _autoSaveInterval = 5;
  int _wordGoal = 0;
  int _pageSize = 50;

  @override
  void initState() {
    super.initState();
    _autoSave = widget.notesProvider.autoSaveEnabled;
    _autoSaveInterval = widget.notesProvider.autoSaveInterval;
    _wordGoal = widget.notesProvider.defaultWordGoal;
    _pageSize = widget.notesProvider.pageSize;
    _fontSize = widget.notesProvider.settingsService.getEditorFontSizeSync();
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(LucideIcons.settings, size: 18, color: theme.secondary),
                const SizedBox(width: 8),
                Text(
                  'SETTINGS',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _sectionTitle('APPEARANCE', theme),
            const SizedBox(height: 10),
            _settingsTile(
              LucideIcons.palette,
              'Theme',
              widget.themeSettings.currentThemeName,
              () {
                Navigator.pop(context);
                ThemeSelectorSheet.show(
                  context,
                  widget.themeSettings.allThemes,
                  widget.themeSettings.currentThemeName,
                  (name) => widget.themeSettings.setTheme(name),
                );
              },
              theme,
            ),
            const SizedBox(height: 8),
            _settingsTile(
              widget.notesProvider.viewMode == ViewMode.list
                  ? LucideIcons.list
                  : LucideIcons.grid,
              'Default View',
              widget.notesProvider.viewMode == ViewMode.list ? 'List' : 'Grid',
              () {
                final newMode = widget.notesProvider.viewMode == ViewMode.list
                    ? ViewMode.grid
                    : ViewMode.list;
                widget.notesProvider.setViewMode(newMode);
                setState(() {});
              },
              theme,
            ),
            const SizedBox(height: 8),
            _settingsTile(
              LucideIcons.arrowUpDown,
              'Sort By',
              _sortLabel(widget.notesProvider.sortMode),
              () {
                const modes = SortMode.values;
                final currentIdx = modes.indexOf(widget.notesProvider.sortMode);
                final nextIdx = (currentIdx + 1) % modes.length;
                widget.notesProvider.setSortMode(modes[nextIdx]);
                setState(() {});
              },
              theme,
            ),
            const SizedBox(height: 20),
            _sectionTitle('EDITOR', theme),
            const SizedBox(height: 10),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.type,
                        size: 16,
                        color: GlassColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text('Font Size', style: GlassTextStyles.bodyMedium),
                      const Spacer(),
                      Text(
                        '${_fontSize.toInt()}',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: theme.secondary,
                      inactiveTrackColor: GlassColors.glassBorder,
                      thumbColor: theme.secondary,
                      overlayColor: theme.secondary.withValues(alpha: 0.15),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: _fontSize,
                      min: 12,
                      max: 24,
                      divisions: 12,
                      onChanged: (v) {
                        setState(() => _fontSize = v);
                        unawaited(
                          widget.notesProvider.settingsService
                              .setEditorFontSize(v),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.save,
                    size: 16,
                    color: GlassColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text('Auto-save', style: GlassTextStyles.bodyMedium),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      setState(() => _autoSave = !_autoSave);
                      widget.notesProvider.setAutoSaveEnabledLocal(_autoSave);
                    },
                    child: AnimatedContainer(
                      duration: 200.ms,
                      width: 44,
                      height: 24,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: _autoSave
                            ? theme.secondary.withValues(alpha: 0.3)
                            : GlassColors.glassWhite,
                        border: Border.all(
                          color: _autoSave
                              ? theme.secondary
                              : GlassColors.glassBorder,
                          width: 1,
                        ),
                      ),
                      child: AnimatedAlign(
                        duration: 200.ms,
                        alignment: _autoSave
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _autoSave
                                ? theme.secondary
                                : GlassColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.clock,
                        size: 16,
                        color: GlassColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Auto-save interval',
                        style: GlassTextStyles.bodyMedium,
                      ),
                      const Spacer(),
                      Text(
                        '${_autoSaveInterval}s',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: theme.secondary,
                      inactiveTrackColor: GlassColors.glassBorder,
                      thumbColor: theme.secondary,
                      overlayColor: theme.secondary.withValues(alpha: 0.15),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: _autoSaveInterval.toDouble().clamp(2.0, 60.0),
                      min: 2,
                      max: 60,
                      divisions: 58,
                      label: '${_autoSaveInterval}s',
                      onChanged: _autoSave
                          ? (v) {
                              setState(() => _autoSaveInterval = v.toInt());
                              widget.notesProvider.setAutoSaveIntervalLocal(
                                _autoSaveInterval,
                              );
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.target,
                        size: 16,
                        color: GlassColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Default word goal',
                        style: GlassTextStyles.bodyMedium,
                      ),
                      const Spacer(),
                      Text(
                        _wordGoal == 0 ? 'off' : '$_wordGoal',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: theme.secondary,
                      inactiveTrackColor: GlassColors.glassBorder,
                      thumbColor: theme.secondary,
                      overlayColor: theme.secondary.withValues(alpha: 0.15),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: _wordGoal.toDouble().clamp(0.0, 2000.0),
                      min: 0,
                      max: 2000,
                      divisions: 40,
                      label: _wordGoal == 0 ? 'off' : '$_wordGoal',
                      onChanged: (v) {
                        setState(() => _wordGoal = v.toInt());
                        widget.notesProvider.setDefaultWordGoalLocal(_wordGoal);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.layers,
                        size: 16,
                        color: GlassColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text('Page size', style: GlassTextStyles.bodyMedium),
                      const Spacer(),
                      Text(
                        '$_pageSize',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: theme.secondary,
                      inactiveTrackColor: GlassColors.glassBorder,
                      thumbColor: theme.secondary,
                      overlayColor: theme.secondary.withValues(alpha: 0.15),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: _pageSize.toDouble().clamp(20.0, 200.0),
                      min: 20,
                      max: 200,
                      divisions: 18,
                      label: '$_pageSize',
                      onChanged: (v) {
                        setState(() => _pageSize = v.toInt());
                        widget.notesProvider.setPageSizeLocal(_pageSize);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _settingsTile(
              LucideIcons.messageCircle,
              'Help & Feedback',
              'Get help with notes, exports, reminders, or privacy',
              () => ZenithSupportSheet.show(
                context,
                profile: ZenithSupportProfiles.notes,
              ),
              theme,
            ),
            const SizedBox(height: 20),
            _settingsTile(
              LucideIcons.shield,
              'Privacy Policy',
              'Local notes, reminders, permissions, and exports',
              () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ZenithLegalDocumentScreen(
                    profile: ZenithSupportProfiles.notes,
                    document: ZenithLegalDocument.privacy,
                  ),
                ),
              ),
              theme,
            ),
            const SizedBox(height: 12),
            _settingsTile(
              LucideIcons.fileText,
              'Terms of Use',
              'Writing, reminders, exports, and local backups',
              () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const ZenithLegalDocumentScreen(
                    profile: ZenithSupportProfiles.notes,
                    document: ZenithLegalDocument.terms,
                  ),
                ),
              ),
              theme,
            ),
            const SizedBox(height: 20),
            _sectionTitle('ABOUT', theme),
            const SizedBox(height: 10),
            GlassContainer(
              padding: const EdgeInsets.all(14),
              borderRadius: 14,
              blur: 10,
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: theme.gradientPrimaryToSecondary(),
                          color: theme.isNothing ? theme.primary : null,
                        ),
                        child: const Icon(
                          LucideIcons.bookOpen,
                          color: GlassColors.textPrimary,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notes',
                            style: GlassTextStyles.bodyMedium.copyWith(
                              color: GlassColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Version 0.95 Beta',
                            style: GlassTextStyles.bodySmall.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(height: 0.5, color: GlassColors.glassBorder),
                  const SizedBox(height: 10),
                  Text(
                    'A glassmorphic note-taking experience with rich text, folders, checklists, and smart search.',
                    style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, ZenithThemeColors theme) {
    return Text(
      title,
      style: GlassTextStyles.labelSmall.copyWith(
        color: GlassColors.textMuted,
        fontSize: 10,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _settingsTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
    ZenithThemeColors theme,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: GlassContainer(
        padding: const EdgeInsets.all(14),
        borderRadius: 14,
        blur: 10,
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GlassTextStyles.bodyMedium),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: theme.secondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  String _sortLabel(SortMode mode) {
    switch (mode) {
      case SortMode.dateModified:
        return 'Date Modified';
      case SortMode.dateCreated:
        return 'Date Created';
      case SortMode.title:
        return 'Title';
    }
  }
}
