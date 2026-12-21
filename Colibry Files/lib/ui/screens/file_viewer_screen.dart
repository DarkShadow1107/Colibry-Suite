import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../../services/storage_path.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io' show Platform;
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/file_item.dart';
import '../../services/file_service.dart';
import '../../services/trash_service.dart';
import '../widgets/transfer_destination.dart';
import 'network_locations_screen.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/file_preview.dart';

class FileViewerScreen extends StatelessWidget {
  final FileItem file;

  const FileViewerScreen({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final fileProvider = context.watch<FileProvider>();
    final theme = themeSettings.currentTheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 380
        ? 16.0
        : screenWidth >= 700
        ? 28.0
        : 24.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 16,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBackButton(context, theme),
                    const SizedBox(height: 16),
                    _buildFileHeader(context, theme, fileProvider),
                    const SizedBox(height: 16),
                    FilePreview(
                      file: file,
                      theme: theme,
                      onOpen: () => _openFile(context, theme),
                    ),
                    const SizedBox(height: 16),
                    _buildActions(context, theme),
                    const SizedBox(height: 16),
                    _buildProperties(context, theme, fileProvider),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context, ZenithThemeColors theme) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => Navigator.pop(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.arrowLeft, size: 18, color: theme.secondary),
          const SizedBox(width: 8),
          Text(
            'Back',
            style: GlassTextStyles.bodyMedium.copyWith(color: theme.secondary),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildFileHeader(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fileProvider,
  ) {
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: file.iconColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: file.iconColor.withValues(alpha: 0.3)),
            ),
            child: Icon(file.icon, size: 28, color: file.iconColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: GlassColors.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  file.isDirectory
                      ? 'Folder'
                      : '${file.extension.toUpperCase().replaceAll('.', '')} File',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: file.iconColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(file.formattedSize, style: GlassTextStyles.bodySmall),
              ],
            ),
          ),
          InkWell(
            onTap: () {
              fileProvider.toggleFavorite(file.path);
            },
            child: Icon(
              LucideIcons.star,
              size: 22,
              color: fileProvider.isFavorite(file.path)
                  ? GlassColors.accentGold
                  : GlassColors.textMuted,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 100.ms).slideY(begin: 0.05);
  }

  Widget _buildActions(BuildContext context, ZenithThemeColors theme) {
    final fp = context.read<FileProvider>();
    final isFile = !file.isDirectory;
    final actions = [
      if (isFile)
        {
          'icon': file.extension == '.apk'
              ? LucideIcons.package
              : LucideIcons.externalLink,
          'label': file.extension == '.apk' ? 'Install' : 'Open',
          'onTap': () => _openFile(context, theme),
        },
      if (isFile)
        {
          'icon': LucideIcons.share2,
          'label': 'Share',
          'onTap': () => _shareFile(context, theme),
        },
      {
        'icon': LucideIcons.pencil,
        'label': 'Rename',
        'onTap': () => _showRenameDialog(context, theme, fp),
      },
      {
        'icon': LucideIcons.copy,
        'label': 'Copy',
        'onTap': () {
          fp.copyToClipboard(paths: [file.path]);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Copied. Open a destination folder and tap Paste here.',
              ),
            ),
          );
        },
      },
      {
        'icon': LucideIcons.folderInput,
        'label': 'Move to…',
        'onTap': () {
          if (fp.clipboardBusy) return;
          fp.copyToClipboard(paths: [file.path], move: true);
          showTransferDestination(
            context,
            fp,
            browseNetwork: () => openNetworkStorage(context),
          );
        },
      },
      if (isFile)
        {
          'icon': LucideIcons.archive,
          'label': 'Compress',
          'onTap': () async {
            final base = p.basenameWithoutExtension(file.name);
            final outName = '$base.zip';
            final ok = await FileService.compressFiles([
              file.path,
            ], p.join(p.dirname(file.path), outName));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'Compressed to $outName' : 'Compress failed',
                  ),
                ),
              );
            }
          },
        },
      {
        'icon': LucideIcons.trash2,
        'label': 'Trash',
        'onTap': () => _showDeleteDialog(context, theme, fp),
        'danger': true,
      },
    ];

    final lowerName = file.name.toLowerCase();
    final canExtract =
        lowerName.endsWith('.zip') ||
        lowerName.endsWith('.tar') ||
        lowerName.endsWith('.tar.gz') ||
        lowerName.endsWith('.tgz');
    if (isFile && file.typeCategory == FileCategory.archive && canExtract) {
      actions.insert(1, {
        'icon': LucideIcons.folderOpen,
        'label': 'Extract',
        'onTap': () => fp.extractArchive(file.path),
      });
    }

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: actions.map((a) {
          final danger = a['danger'] == true;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: a['onTap'] as VoidCallback,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: danger
                    ? GlassColors.accentPink.withValues(alpha: 0.12)
                    : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: danger
                      ? GlassColors.accentPink.withValues(alpha: 0.3)
                      : GlassColors.glassBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    a['icon'] as IconData,
                    size: 14,
                    color: danger ? GlassColors.accentPink : theme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    a['label'] as String,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: danger
                          ? GlassColors.accentPink
                          : GlassColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 200.ms).slideY(begin: 0.05);
  }

  Future<void> _openFile(BuildContext context, ZenithThemeColors theme) async {
    if (file.extension == '.apk' && Platform.isAndroid) {
      await _installApk(context, theme);
      return;
    }
    try {
      final result = await OpenFile.open(file.path);
      if (result.type != ResultType.done && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isNotEmpty
                  ? storageMessage(result.message)
                  : 'Could not open file',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(storageMessage('Could not open file: $e'))));
      }
    }
  }

  /// APK installs need Android's per-app "install unknown apps" grant. Ask
  /// first, send the user to the exact Files page when needed, then retry.
  Future<void> _installApk(
    BuildContext context,
    ZenithThemeColors theme,
  ) async {
    var allowed = await FileService.canRequestPackageInstalls();
    if (!allowed) {
      if (!context.mounted) return;
      final openSettings = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26),
          child: GlassContainer(
            borderRadius: 28,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.primary.withValues(alpha: 0.16),
                    border: Border.all(
                      color: theme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    LucideIcons.shieldCheck,
                    size: 27,
                    color: theme.secondary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Install apps from Files?',
                  textAlign: TextAlign.center,
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: GlassColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Android needs your permission before Files can install '
                  '${file.name}. Allow "Install unknown apps" for Files, '
                  'then come back and tap Install again.',
                  textAlign: TextAlign.center,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            Navigator.pop(dialogContext, false),
                        child: Text(
                          'Not now',
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text(
                          'Open settings',
                          style: GlassTextStyles.labelLarge.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      if (openSettings != true) return;
      await FileService.openInstallSettings();
      if (!context.mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 400));
      allowed = await FileService.canRequestPackageInstalls();
      if (!allowed) return;
    }
    final started = await FileService.installApk(file.path);
    if (!started && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Android could not start the installer for ${file.name}.'),
        ),
      );
    }
  }

  Future<void> _shareFile(BuildContext context, ZenithThemeColors theme) async {
    try {
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: file.name,
        text: file.name,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(storageMessage('Share failed: $e'))));
      }
    }
  }

  Widget _buildProperties(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fileProvider,
  ) {
    final dateFormat = DateFormat('MMM dd, yyyy  HH:mm');

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PROPERTIES',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.primary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          _propertyRow('Name', file.name, theme),
          _propertyRow('Location', storageLabel(file.path), theme),
          if (!file.isDirectory)
            _propertyRow('Size', file.formattedSize, theme),
          if (!file.isDirectory) _propertyRow('Type', file.mimeType, theme),
          if (file.extension.isNotEmpty)
            _propertyRow('Extension', file.extension, theme),
          _propertyRow('Modified', dateFormat.format(file.modifiedDate), theme),
          _propertyRow('Hidden', file.isHidden ? 'Yes' : 'No', theme),
          _propertyRow(
            'Favorite',
            fileProvider.isFavorite(file.path) ? 'Yes' : 'No',
            theme,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 300.ms).slideY(begin: 0.05);
  }

  Widget _propertyRow(String label, String value, ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final controller = TextEditingController(text: file.name);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          width: 380,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'RENAME',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'New name',
                  hintStyle: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textMuted,
                  ),
                  filled: true,
                  fillColor: GlassColors.glassWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: GlassColors.glassBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: GlassColors.glassBorder,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF00E5FF)),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  final success = await fp.renameFile(
                    file.path,
                    controller.text,
                  );
                  if (!context.mounted) return;
                  if (success) {
                    Navigator.pop(ctx);
                    Navigator.pop(context);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not rename item')),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: Text(
                  'RENAME',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final permanent = fp.trashRetentionDays <= 0;
    Future<void> deletePermanently() async {
      final bool success;
      if (file.isDirectory) {
        success = await FileService.deleteDirectory(file.path);
      } else {
        success = await FileService.deleteFile(file.path);
      }
      if (success) await fp.removeFavorite(file.path);
      if (!context.mounted) return;
      if (success) {
        Navigator.pop(context);
        await fp.refresh();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete item')),
        );
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassContainer(
          width: 380,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                LucideIcons.trash2,
                size: 32,
                color: GlassColors.accentPink,
              ),
              const SizedBox(height: 12),
              Text(
                permanent ? 'DELETE PERMANENTLY?' : 'MOVE TO TRASH?',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: GlassColors.accentPink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                file.name,
                style: GlassTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                permanent
                    ? 'Retention is set to 0 days, so this cannot be undone.'
                    : 'You can restore it from the Trash.',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: GlassColors.glassBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        minimumSize: const Size(0, 44),
                      ),
                      child: Text(
                        'CANCEL',
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        if (permanent) {
                          await deletePermanently();
                          return;
                        }
                        final entry = await TrashService.moveToTrash(file.path);
                        if (entry != null) await fp.removeFavorite(file.path);
                        if (!context.mounted) return;
                        if (entry == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                TrashService.lastError ??
                                    'Could not move item to trash',
                              ),
                            ),
                          );
                          return;
                        }
                        final messenger = ScaffoldMessenger.of(context);
                        Navigator.pop(context);
                        fp.invalidateCache();
                        fp.refresh(silent: true);
                        messenger.hideCurrentSnackBar();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('${file.name} moved to trash'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () async {
                                final restored = await TrashService.restore(
                                  entry,
                                );
                                await fp.refresh(silent: true);
                                messenger.hideCurrentSnackBar();
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      restored == null
                                          ? 'Could not restore ${file.name}'
                                          : 'Restored $restored',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GlassColors.accentPink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        minimumSize: const Size(0, 44),
                      ),
                      child: Text(
                        permanent ? 'DELETE' : 'TRASH',
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (!permanent)
                TextButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await deletePermanently();
                  },
                  child: Text(
                    'Delete forever',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
