import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'cached_asset_image.dart';

/// A square, center-cropped thumbnail tile. Full-resolution data is never
/// requested from this widget.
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
    final theme = context.select(
      (ThemeSettings settings) => settings.currentTheme,
    );
    final state = context.select(
      (GalleryProvider gallery) => (
        selected: gallery.isSelected(media.id),
        favorite: gallery.isFavorite(media.id) || media.isFavorite,
        multiSelect: gallery.multiSelectMode,
      ),
    );

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: state.selected ? theme.primary : GlassColors.glassBorder,
            width: state.selected ? 2 : 0.5,
          ),
          boxShadow: state.selected
              ? [
                  BoxShadow(
                    color: theme.primary.withValues(alpha: 0.32),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildThumbnail(),
              _buildOverlay(
                theme,
                state.selected,
                state.favorite,
                state.multiSelect,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final physicalWidth =
            constraints.maxWidth * MediaQuery.devicePixelRatioOf(context);
        final target = const [
          128,
          192,
          256,
          384,
          512,
        ].firstWhere((size) => size >= physicalWidth, orElse: () => 512);
        return CachedAssetImage(
          assetId: media.id,
          width: target,
          height: target,
          quality: 70,
          fit: BoxFit.cover,
          isVideo: media.type == MediaType.video,
        );
      },
    );
  }

  Widget _buildOverlay(
    ZenithThemeColors theme,
    bool isSelected,
    bool isFavorite,
    bool inMultiSelect,
  ) {
    return Positioned.fill(
      child: Stack(
        children: [
          if (media.type == MediaType.video)
            Positioned(
              bottom: 6,
              right: 6,
              child: _badge(
                theme,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.play, size: 10, color: Colors.white),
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
              child: _badge(
                theme,
                Text(
                  'GIF',
                  style: GlassTextStyles.labelSmall.copyWith(
                    fontSize: 8,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (isFavorite)
            Positioned(
              top: 7,
              right: 7,
              child: Icon(
                LucideIcons.heart,
                size: 16,
                color: theme.tertiary,
                shadows: [
                  Shadow(
                    color: theme.tertiary.withValues(alpha: 0.6),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          if (inMultiSelect)
            Positioned(
              top: 7,
              left: 7,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? theme.primary
                      : Colors.black.withValues(alpha: 0.45),
                  border: Border.all(
                    color: isSelected
                        ? theme.secondary
                        : Colors.white.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        LucideIcons.check,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          if (isSelected)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _badge(ZenithThemeColors theme, Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.secondary.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}
