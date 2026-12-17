import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../models/folder.dart';

class FolderCard extends StatelessWidget {
  final Folder folder;
  final int noteCount;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Color? themeColor;

  const FolderCard({
    super.key,
    required this.folder,
    required this.noteCount,
    required this.onTap,
    required this.onLongPress,
    this.themeColor,
  });

  Color _folderColor() {
    switch (folder.color) {
      case 'purple':
        return GlassColors.accentPurple;
      case 'cyan':
        return GlassColors.accentCyan;
      case 'pink':
        return GlassColors.accentPink;
      case 'blue':
        return GlassColors.accentBlue;
      case 'mint':
        return GlassColors.accentMint;
      case 'orange':
        return GlassColors.accentOrange;
      case 'yellow':
        return GlassColors.accentYellow;
      case 'aqua':
        return GlassColors.accentAqua;
      default:
        return GlassColors.accentPurple;
    }
  }

  IconData _folderIcon() {
    switch (folder.icon) {
      case 'star':
        return LucideIcons.star;
      case 'heart':
        return LucideIcons.heart;
      case 'briefcase':
        return LucideIcons.briefcase;
      case 'book':
        return LucideIcons.bookOpen;
      case 'lightbulb':
        return LucideIcons.lightbulb;
      case 'code':
        return LucideIcons.code;
      case 'music':
        return LucideIcons.music;
      case 'camera':
        return LucideIcons.camera;
      case 'home':
        return LucideIcons.home;
      default:
        return LucideIcons.folder;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _folderColor();

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: GlassColors.glassBorder, width: 0.8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: color.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Icon(_folderIcon(), size: 22, color: color),
            ),
            const SizedBox(height: 10),
            Text(
              folder.name,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              '$noteCount ${noteCount == 1 ? 'note' : 'notes'}',
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
