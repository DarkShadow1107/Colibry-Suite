import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/note_card.dart' as nc;

class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final notesProvider = context.watch<NotesProvider>();
    final theme = themeSettings.currentTheme;
    final trashedNotes = notesProvider.trashNotes;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(context, theme, notesProvider),
                  const SizedBox(height: 16),
                  if (trashedNotes.isNotEmpty) ...[
                    _buildTrashInfo(theme, trashedNotes.length),
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    child: trashedNotes.isEmpty
                        ? _buildEmptyState(theme)
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: trashedNotes.length,
                            itemBuilder: (ctx, i) {
                              final note = trashedNotes[i];
                              return Column(
                                    children: [
                                      nc.NoteCard(
                                        note: note,
                                        viewMode: nc.ViewMode.list,
                                        themeColor: theme.secondary,
                                        onTap: () {},
                                        onLongPress: () => _showTrashActions(
                                          context,
                                          theme,
                                          notesProvider,
                                          note.id,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        child: Row(
                                          children: [
                                            GestureDetector(
                                              onTap: () => notesProvider
                                                  .restoreNote(note.id),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: GlassColors.accentMint
                                                      .withValues(alpha: 0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: GlassColors
                                                        .accentMint
                                                        .withValues(alpha: 0.3),
                                                    width: 0.6,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      LucideIcons.rotateCcw,
                                                      size: 12,
                                                      color: GlassColors
                                                          .accentMint,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      'Restore',
                                                      style: GlassTextStyles
                                                          .bodySmall
                                                          .copyWith(
                                                            color: GlassColors
                                                                .accentMint,
                                                            fontSize: 11,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            GestureDetector(
                                              onTap: () =>
                                                  _confirmPermanentDelete(
                                                    context,
                                                    theme,
                                                    notesProvider,
                                                    note.id,
                                                  ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: GlassColors.accentPink
                                                      .withValues(alpha: 0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: GlassColors
                                                        .accentPink
                                                        .withValues(alpha: 0.3),
                                                    width: 0.6,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      LucideIcons.trash,
                                                      size: 12,
                                                      color: GlassColors
                                                          .accentPink,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      'Delete',
                                                      style: GlassTextStyles
                                                          .bodySmall
                                                          .copyWith(
                                                            color: GlassColors
                                                                .accentPink,
                                                            fontSize: 11,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            if (note.deletedAt != null)
                                              Text(
                                                'Deleted ${_formatDate(note.deletedAt!)}',
                                                style: GlassTextStyles.bodySmall
                                                    .copyWith(fontSize: 10),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                  )
                                  .animate()
                                  .fadeIn(duration: 400.ms, delay: (i * 60).ms)
                                  .slideY(begin: 0.05);
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
  ) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(
            LucideIcons.arrowLeft,
            size: 20,
            color: GlassColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: theme.isNothing
                ? null
                : LinearGradient(
                    colors: [theme.primary, GlassColors.accentPink],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: theme.isNothing ? theme.primary : null,
          ),
          child: const Icon(
            LucideIcons.trash2,
            color: GlassColors.textPrimary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TRASH',
              style: GlassTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              '${notesProvider.trashNotes.length} ITEMS',
              style: GlassTextStyles.labelSmall.copyWith(
                color: GlassColors.accentPink,
                fontSize: 9,
              ),
            ),
          ],
        ),
        const Spacer(),
        if (notesProvider.trashNotes.isNotEmpty)
          GestureDetector(
            onTap: () => _confirmEmptyTrash(context, theme, notesProvider),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: GlassColors.accentPink.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: GlassColors.accentPink.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.trash,
                    size: 13,
                    color: GlassColors.accentPink,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Empty',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.accentPink,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  Widget _buildTrashInfo(ZenithThemeColors theme, int count) {
    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: 14,
      blur: 10,
      child: Row(
        children: [
          Icon(LucideIcons.info, size: 16, color: theme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Trashed notes can be restored or permanently deleted.',
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.trash2,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'Trash is empty',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text('Deleted notes appear here', style: GlassTextStyles.bodySmall),
        ],
      ),
    );
  }

  void _showTrashActions(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
    String noteId,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _actionTile(LucideIcons.rotateCcw, 'Restore', () {
              notesProvider.restoreNote(noteId);
              Navigator.pop(ctx);
            }, GlassColors.accentMint),
            const SizedBox(height: 8),
            _actionTile(LucideIcons.trash, 'Delete Permanently', () {
              Navigator.pop(ctx);
              _confirmPermanentDelete(context, theme, notesProvider, noteId);
            }, GlassColors.accentPink),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _actionTile(
    IconData icon,
    String label,
    VoidCallback onTap,
    Color color,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: GlassColors.glassBorder, width: 0.6),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(
              label,
              style: GlassTextStyles.bodyMedium.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmPermanentDelete(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
    String noteId,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text('Delete Permanently?', style: GlassTextStyles.titleSmall),
        content: Text(
          'This action cannot be undone.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GlassTextStyles.bodySmall),
          ),
          TextButton(
            onPressed: () {
              notesProvider.permanentDelete(noteId);
              Navigator.pop(ctx);
            },
            child: Text(
              'Delete',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmEmptyTrash(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text('Empty Trash?', style: GlassTextStyles.titleSmall),
        content: Text(
          'All ${notesProvider.trashNotes.length} items will be permanently deleted. This cannot be undone.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GlassTextStyles.bodySmall),
          ),
          TextButton(
            onPressed: () {
              notesProvider.emptyTrash();
              Navigator.pop(ctx);
            },
            child: Text(
              'Empty Trash',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.month}/${date.day}/${date.year}';
  }
}
