import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/trash_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/theme_selector_sheet.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  static void show(BuildContext context) {
    showDialog(context: context, builder: (ctx) => const SettingsSheet());
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final fileProvider = context.watch<FileProvider>();
    final theme = themeSettings.currentTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassContainer(
        width: 420,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'SETTINGS',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              Text(
                'THEME',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  ThemeSelectorSheet.show(
                    context,
                    themeSettings.allThemes,
                    themeSettings.currentThemeName,
                    (name) => themeSettings.setTheme(name),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GlassColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ThemeSwatch(color: theme.primary, size: 14),
                          const SizedBox(width: 4),
                          _ThemeSwatch(color: theme.secondary, size: 14),
                          const SizedBox(width: 4),
                          _ThemeSwatch(color: theme.tertiary, size: 14),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          themeSettings.currentThemeName,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronDown,
                        size: 18,
                        color: GlassColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'DEFAULT VIEW',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _viewOption(
                    LucideIcons.list,
                    'List',
                    fileProvider.viewMode == ViewMode.list,
                    theme,
                    () {
                      fileProvider.setViewMode(ViewMode.list);
                    },
                  ),
                  const SizedBox(width: 8),
                  _viewOption(
                    LucideIcons.grid,
                    'Grid',
                    fileProvider.viewMode == ViewMode.grid,
                    theme,
                    () {
                      fileProvider.setViewMode(ViewMode.grid);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'DEFAULT SORT',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _showSortPicker(context, theme, fileProvider),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GlassColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _sortIcon(fileProvider.sortMode),
                        size: 18,
                        color: theme.secondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _sortLabel(fileProvider.sortMode),
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textPrimary,
                          ),
                        ),
                      ),
                      Icon(
                        fileProvider.sortAscending
                            ? LucideIcons.arrowUpAZ
                            : LucideIcons.arrowDownZA,
                        size: 16,
                        color: GlassColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'DISPLAY',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GlassColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.eye, size: 18, color: theme.secondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Show hidden files',
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: fileProvider.showHidden,
                      onChanged: (_) => fileProvider.toggleHidden(),
                      activeTrackColor: theme.secondary.withValues(alpha: 0.3),
                      inactiveThumbColor: Colors.white60,
                      inactiveTrackColor: Colors.white12,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'TRASH',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GlassColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.trash2, size: 18, color: theme.secondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Keep deleted files for',
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                        ),
                      ),
                    ),
                    DropdownButton<int>(
                      value: fileProvider.trashRetentionDays,
                      dropdownColor: theme.backgroundCard,
                      underline: const SizedBox.shrink(),
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: theme.secondary,
                      ),
                      items: [
                        for (final days in TrashService.retentionOptions)
                          DropdownMenuItem(
                            value: days,
                            child: Text(
                              days == 0 ? 'Delete at once' : '$days days',
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          fileProvider.setTrashRetentionDays(value);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Older items are erased automatically. 0 days deletes immediately without using the trash.',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'ABOUT',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Version', style: GlassTextStyles.bodyMedium),
                  Text(
                    '0.95 Beta',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Design', style: GlassTextStyles.bodyMedium),
                  Text(
                    'Colibry UI',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ZenithSupportSheet.show(
                  context,
                  profile: ZenithSupportProfiles.files,
                ),
                icon: const Icon(LucideIcons.messageCircle, size: 17),
                label: const Text('Help & Feedback'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.files,
                      document: ZenithLegalDocument.privacy,
                    ),
                  ),
                ),
                icon: const Icon(LucideIcons.shield, size: 17),
                label: const Text('Privacy Policy'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.files,
                      document: ZenithLegalDocument.terms,
                    ),
                  ),
                ),
                icon: const Icon(LucideIcons.fileText, size: 17),
                label: const Text('Terms of Use'),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: Text(
                  'CLOSE',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewOption(
    IconData icon,
    String label,
    bool selected,
    ZenithThemeColors theme,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? theme.primary.withValues(alpha: 0.18)
                : GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? theme.primary : GlassColors.glassBorder,
              width: selected ? 1.2 : 0.6,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: selected ? theme.secondary : GlassColors.textSecondary,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSortPicker(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final modes = [
      {'label': 'Name', 'icon': LucideIcons.arrowUpAZ, 'mode': SortMode.name},
      {
        'label': 'Date Modified',
        'icon': LucideIcons.calendar,
        'mode': SortMode.date,
      },
      {'label': 'Size', 'icon': LucideIcons.hardDrive, 'mode': SortMode.size},
      {'label': 'Type', 'icon': LucideIcons.fileType, 'mode': SortMode.type},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.45,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.arrowUpDown,
                    size: 18,
                    color: theme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'SORT BY',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: modes.length,
                itemBuilder: (_, i) {
                  final m = modes[i];
                  final selected = fp.sortMode == m['mode'];
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      fp.setSortMode(m['mode'] as SortMode);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            m['icon'] as IconData,
                            size: 18,
                            color: selected
                                ? theme.secondary
                                : GlassColors.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              m['label'] as String,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: selected
                                    ? theme.secondary
                                    : GlassColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(
                              LucideIcons.check,
                              size: 18,
                              color: theme.secondary,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: fp,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _directionChip(
                        theme,
                        'Ascending',
                        LucideIcons.arrowUpAZ,
                        fp.sortAscending,
                        () => fp.setSortAscending(true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _directionChip(
                        theme,
                        'Descending',
                        LucideIcons.arrowDownZA,
                        !fp.sortAscending,
                        () => fp.setSortAscending(false),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _directionChip(
    ZenithThemeColors theme,
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.6,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: selected ? theme.secondary : GlassColors.textMuted,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _sortIcon(SortMode mode) {
    switch (mode) {
      case SortMode.name:
        return LucideIcons.arrowUpAZ;
      case SortMode.date:
        return LucideIcons.calendar;
      case SortMode.size:
        return LucideIcons.hardDrive;
      case SortMode.type:
        return LucideIcons.fileType;
    }
  }

  String _sortLabel(SortMode mode) {
    switch (mode) {
      case SortMode.name:
        return 'By Name';
      case SortMode.date:
        return 'By Date';
      case SortMode.size:
        return 'By Size';
      case SortMode.type:
        return 'By Type';
    }
  }
}

class _ThemeSwatch extends StatelessWidget {
  final Color color;
  final double size;

  const _ThemeSwatch({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4),
        ],
      ),
    );
  }
}
