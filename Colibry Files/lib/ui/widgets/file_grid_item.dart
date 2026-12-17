import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/file_item.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import 'file_thumbnail.dart';

class FileGridItem extends StatelessWidget {
  final FileItem file;
  final dynamic theme;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const FileGridItem({
    super.key,
    required this.file,
    required this.theme,
    required this.isSelected,
    required this.isSelectionMode,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primary.withValues(alpha: 0.18)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? theme.primary.withValues(alpha: 0.5)
                : GlassColors.glassBorder,
            width: isSelected ? 1.2 : 0.6,
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FileThumbnail(file: file, size: 48),
                  const SizedBox(height: 8),
                  Text(
                    file.name,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textPrimary,
                      fontWeight: FontWeight.w500,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                  if (!file.isDirectory) ...[
                    const SizedBox(height: 2),
                    Text(
                      file.formattedSize,
                      style: GlassTextStyles.bodySmall.copyWith(
                        fontSize: 9,
                        color: GlassColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelectionMode)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? theme.secondary.withValues(alpha: 0.2)
                        : GlassColors.backgroundCard.withValues(alpha: 0.8),
                    border: Border.all(
                      color: isSelected
                          ? theme.secondary
                          : GlassColors.textMuted,
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? Icon(
                          LucideIcons.check,
                          size: 12,
                          color: theme.secondary,
                        )
                      : null,
                ),
              ),
            if (file.isFavorite && !isSelectionMode)
              const Positioned(
                top: 6,
                right: 6,
                child: Icon(
                  LucideIcons.star,
                  size: 12,
                  color: GlassColors.accentGold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
