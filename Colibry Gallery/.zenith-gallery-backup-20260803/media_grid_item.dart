import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/media_item.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'cached_asset_image.dart';

class MediaGridItem extends StatelessWidget {
  final MediaItem media;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const MediaGridItem({
    super.key,
    required this.media,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;
    final gallery = context.watch<GalleryProvider>();
    final isSelected = gallery.selectedMedia.any((m) => m.id == media.id);
    final inMultiSelect = gallery.multiSelectMode;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? theme.primary
                : GlassColors.glassBorder,
            width: isSelected ? 2 : 0.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildThumbnail(theme),
              _buildOverlay(theme, isSelected, inMultiSelect),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(ZenithThemeColors theme) {
    // Videos: show a recognisable video-tile placeholder. The OS can't
    // decode a video frame cheaply, so we don't try in the grid.
    if (media.type == MediaType.video) {
      return Container(
        color: GlassColors.backgroundCard,
        alignment: Alignment.center,
        child: Icon(
          LucideIcons.video,
          color: theme.secondary.withValues(alpha: 0.6),
          size: 36,
        ),
      );
    }
    final ar =
        (media.width > 0 && media.height > 0) ? media.width / media.height : 1.0;
    final int tw = ar >= 1 ? 512 : (512 * ar).round();
    final int th = ar >= 1 ? (512 / ar).round() : 512;
    return CachedAssetImage(
      assetId: media.id,
      width: tw,
      height: th,
      quality: 80,
      fit: BoxFit.cover,
      isVideo: media.type == MediaType.video,
    );
  }

  Widget _buildOverlay(
    ZenithThemeColors theme,
    bool isSelected,
    bool inMultiSelect,
  ) {
    return Positioned.fill(
      child: Stack(
        children: [
          if (media.type == MediaType.video)
            Positioned(
              bottom: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.play,
                      size: 10,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      media.formattedDuration,
                      style: GlassTextStyles.bodySmall.copyWith(
                        fontSize: 9,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (media.type == MediaType.gif)
            Positioned(
              bottom: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'GIF',
                  style: GlassTextStyles.labelSmall.copyWith(
                    fontSize: 8,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (media.isFavorite)
            Positioned(
              top: 6,
              right: 6,
              child: Icon(
                LucideIcons.heart,
                size: 16,
                color: GlassColors.accentPink,
                shadows: [
                  Shadow(
                    color: GlassColors.accentPink.withValues(alpha: 0.5),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          if (inMultiSelect)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? theme.primary
                      : Colors.black.withValues(alpha: 0.4),
                  border: Border.all(
                    color: isSelected ? theme.primary : Colors.white.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                ),
                child: isSelected
                    ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ),
          if (isSelected)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
