import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../../models/file_item.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import 'file_thumbnail.dart';

class FileListTile extends StatelessWidget {
  final FileItem file;
  final dynamic theme;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const FileListTile({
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
    final dateFormat = DateFormat('MMM dd, HH:mm');

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primary.withValues(alpha: 0.18)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? theme.primary.withValues(alpha: 0.5)
                : GlassColors.glassBorder,
            width: isSelected ? 1.2 : 0.6,
          ),
        ),
        child: Row(
          children: [
            if (isSelectionMode) ...[
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? theme.secondary.withValues(alpha: 0.2)
                      : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? theme.secondary : GlassColors.textMuted,
                    width: 1.5,
                  ),
                ),
                child: isSelected
                    ? Icon(LucideIcons.check, size: 14, color: theme.secondary)
                    : null,
              ),
              const SizedBox(width: 10),
            ],
            FileThumbnail(file: file, size: 40, radius: 10),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          file.name,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (file.isFavorite)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            LucideIcons.star,
                            size: 12,
                            color: GlassColors.accentGold,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        file.isDirectory ? 'Folder' : file.formattedSize,
                        style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dateFormat.format(file.modifiedDate),
                        style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 14,
              color: GlassColors.textMuted.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}
