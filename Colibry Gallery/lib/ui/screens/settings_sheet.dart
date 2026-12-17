import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../../services/app_info.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/theme_selector_sheet.dart';
import 'legal/about_screen.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final gallery = context.watch<GalleryProvider>();
    final theme = themeSettings.currentTheme;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: GlassContainer(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(20),
        borderRadius: 24,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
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
              _sectionLabel('STORAGE', theme),
              const SizedBox(height: 8),
              _toggleTile(
                LucideIcons.folderOpen,
                'Full storage access (Advanced)',
                gallery.fullStorageAccess,
                theme,
                onChanged: (_) async {
                  final granted = await gallery.toggleFullStorageAccess();
                  if (!granted && context.mounted) {
                    await openAppSettings();
                  }
                },
                hint: gallery.fullStorageAccess
                    ? 'Direct disk access enabled — used for "Force disk scan"'
                    : 'Only needed if the system indexer misses your photos. '
                          'On Android 11+ this requires a trip to system settings.',
              ),
              const SizedBox(height: 20),
              _sectionLabel('APPEARANCE', theme),
              const SizedBox(height: 8),
              _settingTile(
                LucideIcons.palette,
                'Theme',
                themeSettings.currentThemeName,
                theme,
                onTap: () {
                  Navigator.pop(context);
                  ThemeSelectorSheet.show(
                    context,
                    GlassColors.themes,
                    themeSettings.currentThemeName,
                    themeSettings.setTheme,
                  );
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.layoutGrid,
                'Default View',
                gallery.viewMode == ViewMode.grid ? 'Grid' : 'Timeline',
                theme,
                onTap: () {
                  final newMode = gallery.viewMode == ViewMode.grid
                      ? ViewMode.timeline
                      : ViewMode.grid;
                  gallery.setViewMode(newMode);
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.maximize2,
                'Grid Size',
                gallery.gridSize.name[0].toUpperCase() +
                    gallery.gridSize.name.substring(1),
                theme,
                trailing: _gridSizeControl(theme, gallery),
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.arrowDownAZ,
                'Sort Order',
                _sortLabel(gallery.sortOrder),
                theme,
                onTap: () => _showSortSheet(context, theme),
              ),
              const SizedBox(height: 20),
              _sectionLabel('PLAYBACK', theme),
              const SizedBox(height: 8),
              _toggleTile(
                LucideIcons.play,
                'Video Autoplay',
                gallery.videoAutoplay,
                theme,
                onChanged: (_) =>
                    gallery.setVideoAutoplay(!gallery.videoAutoplay),
              ),
              const SizedBox(height: 20),
              _sectionLabel('PRIVACY', theme),
              const SizedBox(height: 8),
              _toggleTile(
                LucideIcons.eyeOff,
                'Show Hidden Media',
                gallery.showHidden,
                theme,
                onChanged: (_) => gallery.toggleHidden(),
              ),
              const SizedBox(height: 20),
              _sectionLabel('DATA', theme),
              const SizedBox(height: 8),
              _settingTile(
                LucideIcons.trash2,
                'Clear media cache',
                'Wipe the JSON cache to force a fresh scan',
                theme,
                onTap: () async {
                  await gallery.service.clearMediaCache();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Media cache cleared.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.shield,
                'Recheck permissions',
                'Resync the cached permission state with the OS',
                theme,
                onTap: () async {
                  Navigator.pop(context);
                  await gallery.recheckPermissions();
                },
              ),
              const SizedBox(height: 20),
              _sectionLabel('LEGAL & INFO', theme),
              const SizedBox(height: 8),
              _settingTile(
                LucideIcons.info,
                'About Colibry',
                'Version ${AppInfo.current.version} (${AppInfo.current.build}) · ${AppInfo.current.channel}',
                theme,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  );
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.shield,
                'Privacy Policy',
                'How we handle your data',
                theme,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ZenithLegalDocumentScreen(
                        profile: ZenithSupportProfiles.gallery,
                        document: ZenithLegalDocument.privacy,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.fileText,
                'Terms of Use',
                'Your rights and responsibilities',
                theme,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ZenithLegalDocumentScreen(
                        profile: ZenithSupportProfiles.gallery,
                        document: ZenithLegalDocument.terms,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.messageCircle,
                'Help & Feedback',
                'Report a problem or request an improvement',
                theme,
                onTap: () => ZenithSupportSheet.show(
                  context,
                  profile: ZenithSupportProfiles.gallery,
                ),
              ),
              const SizedBox(height: 6),
              _settingTile(
                LucideIcons.package,
                'App Info',
                'v${AppInfo.current.version} · build ${AppInfo.current.build}',
                theme,
                onTap: () => _showAppInfoDialog(context, theme),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05);
  }

  void _showAppInfoDialog(BuildContext context, ZenithThemeColors theme) {
    const info = AppInfo.current;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          padding: const EdgeInsets.all(20),
          borderRadius: 20,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.package, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'APP INFO',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _infoRow('Version', info.version, theme),
              _infoRow('Build', info.build, theme),
              _infoRow('Channel', info.channel, theme),
              _infoRow('Package', info.packageName, theme),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'CLOSE',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String k, String v, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              k,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
                fontSize: 11,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textPrimary,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _sortLabel(SortOrder o) {
    switch (o) {
      case SortOrder.dateDesc:
        return 'Newest first';
      case SortOrder.dateAsc:
        return 'Oldest first';
      case SortOrder.nameAsc:
        return 'Name (A→Z)';
      case SortOrder.nameDesc:
        return 'Name (Z→A)';
      case SortOrder.sizeDesc:
        return 'Largest first';
      case SortOrder.sizeAsc:
        return 'Smallest first';
    }
  }

  void _showSortSheet(BuildContext context, ZenithThemeColors theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassContainer(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        borderRadius: 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SORT BY',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            ...SortOrder.values.map((s) => _sortRow(context, s, theme)),
          ],
        ),
      ),
    );
  }

  Widget _sortRow(BuildContext context, SortOrder s, ZenithThemeColors theme) {
    final gallery = context.read<GalleryProvider>();
    final selected = gallery.sortOrder == s;
    return GestureDetector(
      onTap: () {
        gallery.setSortOrder(s);
        Navigator.pop(context);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.5,
          ),
        ),
        child: Row(
          children: [
            if (selected)
              Icon(LucideIcons.check, size: 14, color: theme.secondary)
            else
              const SizedBox(width: 14),
            const SizedBox(width: 10),
            Text(
              _sortLabel(s),
              style: GlassTextStyles.bodyMedium.copyWith(
                color: selected ? theme.secondary : GlassColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label, ZenithThemeColors theme) {
    return Text(
      label,
      style: GlassTextStyles.labelSmall.copyWith(
        color: theme.secondary,
        letterSpacing: 1.2,
        fontSize: 10,
      ),
    );
  }

  Widget _settingTile(
    IconData icon,
    String title,
    String value,
    ZenithThemeColors theme, {
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: GlassColors.glassBorder, width: 0.5),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: theme.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    value,
                    style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else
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

  Widget _toggleTile(
    IconData icon,
    String title,
    bool value,
    ZenithThemeColors theme, {
    required ValueChanged<bool> onChanged,
    String? hint,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: theme.secondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (hint != null)
                  Text(
                    hint,
                    style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
                  ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.primary,
            inactiveThumbColor: GlassColors.textMuted,
            inactiveTrackColor: GlassColors.glassBorder,
          ),
        ],
      ),
    );
  }

  Widget _gridSizeControl(ZenithThemeColors theme, GalleryProvider gallery) {
    final sizes = [GridSize.small, GridSize.medium, GridSize.large];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: sizes.map((s) {
        final isSelected = gallery.gridSize == s;
        return GestureDetector(
          onTap: () => gallery.setGridSize(s),
          child: Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.primary.withValues(alpha: 0.2)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isSelected ? theme.primary : GlassColors.glassBorder,
                width: 0.5,
              ),
            ),
            child: Center(
              child: Text(
                s.name[0].toUpperCase(),
                style: GlassTextStyles.labelSmall.copyWith(
                  fontSize: 9,
                  color: isSelected ? theme.secondary : GlassColors.textMuted,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
