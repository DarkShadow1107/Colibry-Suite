import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/album.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'cached_asset_image.dart';

class AlbumCard extends StatelessWidget {
  final Album album;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: GlassColors.glassBorder, width: 0.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(aspectRatio: 1, child: _buildCover()),
              Expanded(child: _buildInfo()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCover() {
    if (album.coverPath.isEmpty) {
      return Container(
        color: GlassColors.backgroundCard,
        child: const Center(
          child: Icon(
            LucideIcons.image,
            color: GlassColors.textMuted,
            size: 32,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size =
            (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .round()
                .clamp(96, 512);
        return CachedAssetImage(
          assetId: album.coverPath,
          width: size,
          height: size,
          quality: 75,
          fit: BoxFit.cover,
        );
      },
    );
  }

  Widget _buildInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        color: GlassColors.glassWhite,
        border: Border(
          top: BorderSide(color: GlassColors.glassBorder, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            album.name,
            style: GlassTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: GlassColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '${album.mediaCount} items',
            style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }
}
