import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/folder.dart';
import '../../providers/notes_provider.dart';
import '../../providers/folders_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/folder_card.dart';

class FoldersScreen extends StatefulWidget {
  const FoldersScreen({super.key});

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  static const _folderColors = [
    'purple',
    'cyan',
    'pink',
    'blue',
    'mint',
    'orange',
    'yellow',
    'aqua',
  ];

  static const _folderIcons = [
    'folder',
    'star',
    'heart',
    'briefcase',
    'book',
    'lightbulb',
    'code',
    'music',
    'camera',
    'home',
  ];

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final foldersProvider = context.watch<FoldersProvider>();
    final notesProvider = context.watch<NotesProvider>();
    final theme = themeSettings.currentTheme;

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
                  _buildHeader(context, theme),
                  const SizedBox(height: 16),
                  Expanded(
                    child: foldersProvider.allFolders.isEmpty
                        ? _buildEmptyState(theme)
                        : GridView.builder(
                            physics: const BouncingScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 0.9,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                ),
                            itemCount: foldersProvider.allFolders.length,
                            itemBuilder: (ctx, i) {
                              final folder = foldersProvider.allFolders[i];
                              final count = foldersProvider.getNoteCount(
                                folder.id,
                                notesProvider.allNotes,
                              );
                              return FolderCard(
                                    folder: folder,
                                    noteCount: count,
                                    themeColor: theme.secondary,
                                    onTap: () {
                                      notesProvider.setFolder(folder.id);
                                      Navigator.pop(context);
                                    },
                                    onLongPress: () => _showFolderOptions(
                                      context,
                                      theme,
                                      foldersProvider,
                                      folder,
                                    ),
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
      floatingActionButton: _buildFAB(context, theme),
    );
  }

  Widget _buildHeader(BuildContext context, ZenithThemeColors theme) {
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
            gradient: theme.gradientPrimaryToSecondary(),
            color: theme.isNothing ? theme.primary : null,
          ),
          child: const Icon(
            LucideIcons.folder,
            color: GlassColors.textPrimary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FOLDERS',
              style: GlassTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              'ORGANIZE NOTES',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.folderOpen,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'No folders yet',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text('Tap + to create a folder', style: GlassTextStyles.bodySmall),
        ],
      ),
    );
  }

  Widget _buildFAB(BuildContext context, ZenithThemeColors theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 50),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: theme.gradientPrimaryToSecondary(),
        color: theme.isNothing ? theme.primary : null,
        boxShadow: [
          BoxShadow(
            color: theme.secondary.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton(
        backgroundColor: Colors.transparent,
        elevation: 0,
        onPressed: () => _showCreateFolderSheet(context, theme),
        child: const Icon(
          LucideIcons.plus,
          color: GlassColors.textPrimary,
          size: 26,
        ),
      ),
    );
  }

  void _showCreateFolderSheet(BuildContext context, ZenithThemeColors theme) {
    final nameController = TextEditingController();
    String selectedColor = 'purple';
    String selectedIcon = 'folder';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'NEW FOLDER',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
              const SizedBox(height: 16),
              GlassContainer(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                borderRadius: 14,
                blur: 10,
                child: TextField(
                  controller: nameController,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Folder name...',
                    hintStyle: GlassTextStyles.bodySmall,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  autofocus: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'COLOR',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _folderColors.map((c) {
                  final color = _colorFromString(c);
                  final selected = selectedColor == c;
                  return GestureDetector(
                    onTap: () => setModalState(() => selectedColor = c),
                    child: AnimatedContainer(
                      duration: 200.ms,
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withValues(alpha: 0.8),
                        border: Border.all(
                          color: selected ? Colors.white : Colors.transparent,
                          width: 2,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check,
                              size: 16,
                              color: GlassColors.textPrimary,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'ICON',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _folderIcons.map((ic) {
                  final selected = selectedIcon == ic;
                  return GestureDetector(
                    onTap: () => setModalState(() => selectedIcon = ic),
                    child: AnimatedContainer(
                      duration: 200.ms,
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.primary.withValues(alpha: 0.2)
                            : GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.8,
                        ),
                      ),
                      child: Icon(
                        _iconFromString(ic),
                        size: 18,
                        color: selected
                            ? theme.secondary
                            : GlassColors.textMuted,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: GestureDetector(
                  onTap: () {
                    if (nameController.text.trim().isNotEmpty) {
                      context.read<FoldersProvider>().createFolder(
                        Folder(
                          name: nameController.text.trim(),
                          color: selectedColor,
                          icon: selectedIcon,
                        ),
                      );
                      Navigator.pop(ctx);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: theme.gradientPrimaryToSecondary(),
                      color: theme.isNothing ? theme.primary : null,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        'CREATE FOLDER',
                        style: GlassTextStyles.labelLarge.copyWith(
                          color: GlassColors.textPrimary,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFolderOptions(
    BuildContext context,
    ZenithThemeColors theme,
    FoldersProvider foldersProvider,
    Folder folder,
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
            Text(
              folder.name,
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            _optionTile(LucideIcons.edit, 'Rename', () {
              Navigator.pop(ctx);
              _showRenameDialog(context, theme, foldersProvider, folder);
            }),
            _optionTile(LucideIcons.palette, 'Change Color', () {
              Navigator.pop(ctx);
              _showColorChangeSheet(context, theme, foldersProvider, folder);
            }),
            _optionTile(LucideIcons.trash, 'Delete', () async {
              final navigator = Navigator.of(ctx);
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  backgroundColor: theme.backgroundCard,
                  title: Text(
                    'Delete folder?',
                    style: GlassTextStyles.titleSmall,
                  ),
                  content: const Text(
                    'Notes in this folder and its subfolders will move to the root.',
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
              if (confirmed != true) return;
              if (navigator.mounted) navigator.pop();
              await foldersProvider.deleteFolder(folder.id);
            }, color: GlassColors.accentPink),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _optionTile(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: GlassColors.glassBorder, width: 0.6),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color ?? GlassColors.textSecondary),
            const SizedBox(width: 10),
            Text(
              label,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: color ?? GlassColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRenameDialog(
    BuildContext context,
    ZenithThemeColors theme,
    FoldersProvider foldersProvider,
    Folder folder,
  ) {
    final controller = TextEditingController(text: folder.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text('Rename Folder', style: GlassTextStyles.titleSmall),
        content: GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          borderRadius: 14,
          blur: 10,
          child: TextField(
            controller: controller,
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textPrimary,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
            ),
            autofocus: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GlassTextStyles.bodySmall),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                foldersProvider.renameFolder(folder.id, controller.text.trim());
              }
              Navigator.pop(ctx);
            },
            child: Text(
              'Rename',
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }

  void _showColorChangeSheet(
    BuildContext context,
    ZenithThemeColors theme,
    FoldersProvider foldersProvider,
    Folder folder,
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FOLDER COLOR',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _folderColors.map((c) {
                final color = _colorFromString(c);
                final selected = folder.color == c;
                return GestureDetector(
                  onTap: () {
                    foldersProvider.updateFolderColor(folder.id, c);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: 0.8),
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check,
                            size: 18,
                            color: GlassColors.textPrimary,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Color _colorFromString(String name) {
    switch (name) {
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

  IconData _iconFromString(String name) {
    switch (name) {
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
}
