import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../../models/album.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/album_card.dart';
import 'album_media_screen.dart';

class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<GalleryProvider>().loadMedia();
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final gallery = context.watch<GalleryProvider>();
    final theme = themeSettings.currentTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 520
            ? 520.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildHeader(theme),
                    Expanded(
                      child: gallery.albums.isEmpty
                          ? _buildEmpty(theme)
                          : _buildAlbumGrid(theme, gallery),
                    ),
                    _buildFooter(theme),
                  ],
                ),
              ),
              floatingActionButton: _buildFAB(theme),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 12),
          Icon(LucideIcons.folderOpen, size: 20, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ALBUMS',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.5,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'BROWSE COLLECTIONS',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildAlbumGrid(ZenithThemeColors theme, GalleryProvider gallery) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 3 : 2;
        final tileWidth =
            (constraints.maxWidth - 48 - 10 * (columns - 1)) / columns;
        final scale = MediaQuery.textScalerOf(context);
        final footerHeight = 24 + scale.scale(20) + scale.scale(14);
        return _albumGrid(theme, gallery, columns, tileWidth + footerHeight);
      },
    );
  }

  Widget _albumGrid(
    ZenithThemeColors theme,
    GalleryProvider gallery,
    int columns,
    double tileHeight,
  ) {
    return RefreshIndicator(
      color: theme.primary,
      backgroundColor: GlassColors.backgroundCard,
      onRefresh: () => gallery.refresh(),
      child: GridView.builder(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 80),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          mainAxisExtent: tileHeight,
        ),
        itemCount: gallery.albums.length,
        itemBuilder: (context, index) {
          final album = gallery.albums[index];
          return AlbumCard(
            album: album,
            onTap: () {
              if (album.id == '__ALL__') {
                gallery.setAlbum('all');
                Navigator.pop(context);
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AlbumMediaScreen(album: album),
                ),
              );
            },
            onLongPress: album.isAuto
                ? null
                : () => _showAlbumMenu(album, theme),
          );
        },
      ),
    );
  }

  Widget _buildEmpty(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.folderOpen,
            size: 48,
            color: GlassColors.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            'NO ALBUMS',
            style: GlassTextStyles.titleSmall.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
      child: Text(
        'v0.96 Beta',
        style: GlassTextStyles.bodySmall.copyWith(
          fontSize: 9,
          color: GlassColors.textMuted,
        ),
      ),
    );
  }

  Widget _buildFAB(ZenithThemeColors theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: FloatingActionButton(
        backgroundColor: theme.primary,
        onPressed: () => _showCreateAlbumDialog(theme),
        child: const Icon(LucideIcons.plus, color: Colors.white),
      ),
    );
  }

  void _showAlbumMenu(Album album, ZenithThemeColors theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassContainer(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        borderRadius: 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              album.name,
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            _menuItem(LucideIcons.edit, 'Rename', theme.secondary, () {
              Navigator.pop(context);
              _showRenameDialog(album, theme);
            }),
            _menuItem(LucideIcons.trash2, 'Delete', GlassColors.accentPink, () {
              Navigator.pop(context);
              _confirmDeleteAlbum(album, theme);
            }),
            _menuItem(LucideIcons.x, 'Cancel', GlassColors.textMuted, () {
              Navigator.pop(context);
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAlbum(Album album, ZenithThemeColors theme) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: Text('Delete album?', style: GlassTextStyles.titleSmall),
        content: Text(
          'Delete "${album.name}"? Media files will not be deleted.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'DELETE',
              style: TextStyle(color: GlassColors.accentPink),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context.read<GalleryProvider>().deleteUserAlbum(album.id);
    }
  }

  void _showRenameDialog(Album album, ZenithThemeColors theme) {
    final controller = TextEditingController(text: album.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text(
          'Rename Album',
          style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary),
        ),
        content: TextField(
          controller: controller,
          style: GlassTextStyles.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Album name',
            hintStyle: GlassTextStyles.bodySmall,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: GlassColors.glassBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCEL',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              unawaited(
                context.read<GalleryProvider>().renameUserAlbum(
                  album.id,
                  controller.text,
                ),
              );
            },
            child: Text(
              'SAVE',
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuItem(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: GlassTextStyles.bodyMedium.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateAlbumDialog(ZenithThemeColors theme) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text(
          'New Album',
          style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary),
        ),
        content: TextField(
          controller: controller,
          style: GlassTextStyles.bodyMedium,
          decoration: InputDecoration(
            hintText: 'Album name',
            hintStyle: GlassTextStyles.bodySmall,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: GlassColors.glassBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: GlassColors.glassBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCEL',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                unawaited(
                  context.read<GalleryProvider>().createUserAlbum(name),
                );
              }
            },
            child: Text(
              'CREATE',
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }
}
