import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../models/note.dart';

class NoteCard extends StatelessWidget {
  final Note note;
  final ViewMode viewMode;
  final bool isSelected;
  final bool isMultiSelecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Color? themeColor;

  const NoteCard({
    super.key,
    required this.note,
    this.viewMode = ViewMode.list,
    this.isSelected = false,
    this.isMultiSelecting = false,
    required this.onTap,
    required this.onLongPress,
    this.themeColor,
  });

  Color _noteColorFromLabel() {
    switch (note.color) {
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
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final noteColor = _noteColorFromLabel();
    final hasColor = note.color.isNotEmpty;

    if (viewMode == ViewMode.grid) {
      return _buildGridCard(noteColor, hasColor);
    }
    return _buildListCard(noteColor, hasColor);
  }

  Widget _buildListCard(Color noteColor, bool hasColor) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedOpacity(
        opacity: isSelected ? 0.85 : 1.0,
        duration: 200.ms,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? (themeColor ?? GlassColors.accentCyan)
                  : GlassColors.glassBorder,
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasColor)
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: noteColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 14,
                      right: 14,
                      top: 12,
                      bottom: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                note.title.isEmpty ? 'Untitled' : note.title,
                                style: GlassTextStyles.bodyMedium.copyWith(
                                  color: GlassColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (note.isPinned)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  LucideIcons.pin,
                                  size: 13,
                                  color: (themeColor ?? GlassColors.accentCyan)
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            if (note.isChecklist)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  LucideIcons.checkSquare,
                                  size: 13,
                                  color: GlassColors.textMuted,
                                ),
                              ),
                            if (note.inkStrokes.isNotEmpty)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.draw_rounded,
                                  size: 13,
                                  color: GlassColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          note.preview,
                          style: GlassTextStyles.bodySmall.copyWith(
                            fontSize: 12,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              _formatDate(note.updatedAt),
                              style: GlassTextStyles.bodySmall.copyWith(
                                fontSize: 10,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const Spacer(),
                            if (note.labels.isNotEmpty) ...[
                              ...note.labels
                                  .take(2)
                                  .map(
                                    (l) => Container(
                                      margin: const EdgeInsets.only(right: 4),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            (themeColor ??
                                                    GlassColors.accentCyan)
                                                .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color:
                                              (themeColor ??
                                                      GlassColors.accentCyan)
                                                  .withValues(alpha: 0.25),
                                          width: 0.5,
                                        ),
                                      ),
                                      child: Text(
                                        l,
                                        style: GlassTextStyles.bodySmall
                                            .copyWith(
                                              fontSize: 9,
                                              color:
                                                  themeColor ??
                                                  GlassColors.accentCyan,
                                            ),
                                      ),
                                    ),
                                  ),
                              if (note.labels.length > 2)
                                Text(
                                  '+${note.labels.length - 2}',
                                  style: GlassTextStyles.bodySmall.copyWith(
                                    fontSize: 9,
                                    color: GlassColors.textMuted,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (isMultiSelecting)
                  Container(
                    width: 40,
                    alignment: Alignment.center,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? (themeColor ?? GlassColors.accentCyan)
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected
                              ? (themeColor ?? GlassColors.accentCyan)
                              : GlassColors.textMuted,
                          width: 1.5,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              LucideIcons.check,
                              size: 13,
                              color: GlassColors.textPrimary,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGridCard(Color noteColor, bool hasColor) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedOpacity(
        opacity: isSelected ? 0.85 : 1.0,
        duration: 200.ms,
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? (themeColor ?? GlassColors.accentCyan)
                  : GlassColors.glassBorder,
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasColor)
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: noteColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              note.title.isEmpty ? 'Untitled' : note.title,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: GlassColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (note.isPinned)
                            Icon(
                              LucideIcons.pin,
                              size: 12,
                              color: (themeColor ?? GlassColors.accentCyan)
                                  .withValues(alpha: 0.7),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          note.preview,
                          style: GlassTextStyles.bodySmall,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            _formatDate(note.updatedAt),
                            style: GlassTextStyles.bodySmall.copyWith(
                              fontSize: 10,
                            ),
                          ),
                          const Spacer(),
                          if (note.isChecklist)
                            const Icon(
                              LucideIcons.checkSquare,
                              size: 12,
                              color: GlassColors.textMuted,
                            ),
                          if (note.inkStrokes.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.only(left: 5),
                              child: Icon(
                                Icons.draw_rounded,
                                size: 12,
                                color: GlassColors.textMuted,
                              ),
                            ),
                          if (isMultiSelecting)
                            Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? (themeColor ?? GlassColors.accentCyan)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: isSelected
                                      ? (themeColor ?? GlassColors.accentCyan)
                                      : GlassColors.textMuted,
                                  width: 1.2,
                                ),
                              ),
                              child: isSelected
                                  ? const Icon(
                                      LucideIcons.check,
                                      size: 11,
                                      color: GlassColors.textPrimary,
                                    )
                                  : null,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.month}/${date.day}/${date.year}';
  }
}

enum ViewMode { list, grid }
