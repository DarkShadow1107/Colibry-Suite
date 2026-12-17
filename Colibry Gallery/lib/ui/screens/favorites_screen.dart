import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../../models/media_item.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';
import '../../ui/widgets/media_grid_item.dart';
import '../../ui/widgets/cached_asset_image.dart';
import '../screens/viewer_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  bool _slideshowMode = false;
  int _slideshowIndex = 0;

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final gallery = context.watch<GalleryProvider>();
    final theme = themeSettings.currentTheme;
    final favs = gallery.favorites;

    if (_slideshowMode && favs.isNotEmpty) {
      return _buildSlideshow(theme, favs);
    }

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
                    _buildHeader(theme, favs.length),
                    Expanded(
                      child: favs.isEmpty
                          ? _buildEmpty(theme)
                          : _buildGrid(theme, gallery, favs),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme, int count) {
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
          const Icon(
            LucideIcons.heart,
            size: 20,
            color: GlassColors.accentPink,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FAVORITES',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.5,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '$count ITEMS',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          if (count > 0)
            GestureDetector(
              onTap: () => setState(() => _slideshowMode = true),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.5,
                  ),
                ),
                child: Icon(LucideIcons.play, size: 18, color: theme.secondary),
              ),
            ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildGrid(
    ZenithThemeColors theme,
    GalleryProvider gallery,
    List<MediaItem> favs,
  ) {
    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: gallery.gridCrossAxisCount,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1,
      ),
      itemCount: favs.length,
      itemBuilder: (context, index) {
        final media = favs[index];
        return MediaGridItem(
          media: media,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    ViewerScreen(mediaList: favs, initialIndex: index),
              ),
            );
          },
          onLongPress: () => _showRemoveDialog(media, theme),
        );
      },
    );
  }

  Widget _buildEmpty(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.heart, size: 48, color: GlassColors.textMuted),
          const SizedBox(height: 12),
          Text(
            'NO FAVORITES',
            style: GlassTextStyles.titleSmall.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Heart items to add them here',
            style: GlassTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildSlideshow(ZenithThemeColors theme, List<MediaItem> favs) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _slideshowMode = false),
        child: Stack(
          children: [
            PageView.builder(
              itemCount: favs.length,
              onPageChanged: (i) => setState(() => _slideshowIndex = i),
              itemBuilder: (context, index) {
                final media = favs[index];
                return Center(
                  child: CachedAssetImage(
                    assetId: media.id,
                    width: 1024,
                    height: 1024,
                    quality: 90,
                    fit: BoxFit.contain,
                  ),
                );
              },
            ),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  '${_slideshowIndex + 1} / ${favs.length}',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRemoveDialog(MediaItem media, ZenithThemeColors theme) {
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
            const Icon(
              LucideIcons.heart,
              size: 32,
              color: GlassColors.accentPink,
            ),
            const SizedBox(height: 12),
            Text(
              'Remove from favorites?',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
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
                    context.read<GalleryProvider>().toggleFavorite(media.id);
                    Navigator.pop(context);
                  },
                  child: Text(
                    'REMOVE',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.accentPink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
