import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path/path.dart' as p;
import '../../services/storage_path.dart';
import 'package:provider/provider.dart';
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/file_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/animated_gradient_bg.dart';
import 'file_viewer_screen.dart';

class FavoritesScreen extends StatelessWidget {
  final ValueChanged<String>? onOpenFolder;
  const FavoritesScreen({super.key, this.onOpenFolder});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final fileProvider = context.watch<FileProvider>();
    final theme = themeSettings.currentTheme;
    final favorites = fileProvider.favorites;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FAVORITES',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.primary,
                letterSpacing: 1.2,
              ),
            ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
            const SizedBox(height: 12),
            if (favorites.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => fileProvider.selectAll(paths: favorites),
                  icon: const Icon(LucideIcons.checkSquare),
                  label: const Text('Select all'),
                ),
              ),
            if (favorites.isEmpty)
              GlassContainer(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        const Icon(
                          LucideIcons.star,
                          size: 40,
                          color: GlassColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No favorites yet',
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Long press a file or folder to add it',
                          style: GlassTextStyles.bodySmall.copyWith(
                            color: GlassColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                  .animate()
                  .fadeIn(duration: 500.ms, delay: 100.ms)
                  .slideY(begin: 0.05)
            else
              GlassContainer(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ...favorites.asMap().entries.map((entry) {
                      final index = entry.key;
                      final path = entry.value;
                      final name = atStorageRoot(path) ? storageLabel(path) : p.basename(path);
                      bool isDir;
                      try {
                        isDir = Directory(path).existsSync();
                      } catch (_) {
                        isDir = false;
                      }

                      return GestureDetector(
                            onLongPress: () =>
                                fileProvider.startSelectionMode(path),
                            onTap: () {
                              if (fileProvider.isSelectionMode) {
                                fileProvider.toggleSelection(path);
                              } else if (isDir) {
                                onOpenFolder?.call(path);
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: GlassColors.glassWhite,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: GlassColors.glassBorder,
                                  width: 0.6,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    fileProvider.selectedPaths.contains(path)
                                        ? LucideIcons.checkSquare
                                        : isDir
                                        ? LucideIcons.folder
                                        : LucideIcons.star,
                                    size: 18,
                                    color: isDir
                                        ? const Color(0xFFFFCC00)
                                        : GlassColors.accentGold,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name.isEmpty ? storageLabel(path) : name,
                                          style: GlassTextStyles.bodyMedium
                                              .copyWith(
                                                color: GlassColors.textPrimary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          atStorageRoot(path) ? 'Storage location' : storageLabel(path),
                                          style: GlassTextStyles.bodySmall
                                              .copyWith(
                                                color: GlassColors.textMuted,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () =>
                                        fileProvider.toggleFavorite(path),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(
                                        LucideIcons.starOff,
                                        size: 16,
                                        color: GlassColors.accentPink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  InkWell(
                                    onTap: () async {
                                      if (isDir) {
                                        if (onOpenFolder != null) {
                                          onOpenFolder!(path);
                                        } else {
                                          fileProvider.navigateTo(path);
                                        }
                                        return;
                                      }
                                      final file =
                                          await FileService.getFileItem(path);
                                      if (file == null || !context.mounted) {
                                        return;
                                      }
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AnimatedGradientBg(
                                            theme: theme,
                                            child: FileViewerScreen(file: file),
                                          ),
                                        ),
                                      );
                                    },
                                    child: const Icon(
                                      LucideIcons.chevronRight,
                                      size: 16,
                                      color: GlassColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .animate(delay: (50 * index).ms)
                          .fadeIn(duration: 300.ms)
                          .slideY(begin: 0.05);
                    }),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
