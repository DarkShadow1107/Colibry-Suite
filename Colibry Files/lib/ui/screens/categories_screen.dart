import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/file_item.dart';
import '../../services/file_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final Map<String, _CategoryData> _categories = {};
  List<String> _basePaths = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final fp = context.read<FileProvider>();
    final cats = {
      'image': _CategoryData(
        'Images',
        LucideIcons.image,
        const Color(0xFF00FF88),
      ),
      'video': _CategoryData(
        'Videos',
        LucideIcons.video,
        const Color(0xFFFF2E93),
      ),
      'audio': _CategoryData(
        'Audio',
        LucideIcons.music,
        const Color(0xFF8A2BE2),
      ),
      'document': _CategoryData(
        'Documents',
        LucideIcons.fileText,
        const Color(0xFF1E88E5),
      ),
      'archive': _CategoryData(
        'Archives',
        LucideIcons.archive,
        const Color(0xFFFFA500),
      ),
      'apk': _CategoryData(
        'APKs',
        LucideIcons.package,
        const Color(0xFF00E5FF),
      ),
    };

    List<String> basePaths;
    try {
      basePaths = (await FileService.getStorageDirectories())
          .map((location) => location.path)
          .toList(growable: false);
    } catch (e) {
      debugPrint('Categories: unable to load storage locations: $e');
      basePaths = const [];
    }

    Map<FileCategory, CategoryStats> breakdown = {};
    try {
      breakdown = await fp.getCategoryBreakdown(
        basePaths: basePaths.isEmpty ? null : basePaths,
      );
    } catch (e) {
      debugPrint('Categories: unable to load breakdown: $e');
    }

    for (final entry in cats.entries) {
      final category = _categoryFromKey(entry.key);
      final stats = breakdown[category];
      if (stats != null) {
        entry.value.fileCount = stats.count;
        entry.value.totalSize = stats.totalSize;
      }
    }

    if (!mounted) return;
    setState(() {
      _categories.addAll(cats);
      _basePaths = basePaths;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: theme.secondary,
          strokeWidth: 2,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CATEGORIES',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.primary,
                letterSpacing: 1.2,
              ),
            ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final cat = _categories.values.elementAt(index);
                return _buildCategoryCard(context, theme, cat)
                    .animate(delay: (100 * index).ms)
                    .fadeIn(duration: 400.ms)
                    .slideY(begin: 0.05);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    ZenithThemeColors theme,
    _CategoryData cat,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _openCategoryFiles(context, cat),
      child: GlassContainer(
        borderRadius: 20,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: cat.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cat.color.withValues(alpha: 0.3)),
              ),
              child: Icon(cat.icon, size: 20, color: cat.color),
            ),
            const SizedBox(height: 8),
            Text(
              cat.name,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${cat.fileCount} files  \u00B7  ${_formatBytes(cat.totalSize)}',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCategoryFiles(BuildContext context, _CategoryData cat) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: _CategoryFileList(
          category: cat.name.toLowerCase(),
          color: cat.color,
          basePaths: _basePaths.isEmpty ? null : _basePaths,
        ),
      ),
    );
  }

  FileCategory _categoryFromKey(String key) {
    switch (key) {
      case 'image':
        return FileCategory.image;
      case 'video':
        return FileCategory.video;
      case 'audio':
        return FileCategory.audio;
      case 'document':
        return FileCategory.document;
      case 'archive':
        return FileCategory.archive;
      case 'apk':
        return FileCategory.apk;
      default:
        return FileCategory.other;
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  ZenithThemeColors get theme => context.read<ThemeSettings>().currentTheme;
}

class _CategoryData {
  final String name;
  final IconData icon;
  final Color color;
  int fileCount = 0;
  int totalSize = 0;

  _CategoryData(this.name, this.icon, this.color);
}

class _CategoryFileList extends StatefulWidget {
  final String category;
  final Color color;
  final List<String>? basePaths;

  const _CategoryFileList({
    required this.category,
    required this.color,
    this.basePaths,
  });

  @override
  State<_CategoryFileList> createState() => _CategoryFileListState();
}

class _CategoryFileListState extends State<_CategoryFileList> {
  List<FileItem> _files = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    final fp = context.read<FileProvider>();
    final files = await fp.getFilesByCategory(
      widget.category,
      basePaths: widget.basePaths,
    );
    if (!mounted) return;
    setState(() {
      _files = files;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeSettings>();
    final fp = context.watch<FileProvider>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white24,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Icon(LucideIcons.folderSearch, size: 18, color: widget.color),
              const SizedBox(width: 8),
              Text(
                widget.category.toUpperCase(),
                style: GlassTextStyles.titleSmall.copyWith(
                  color: widget.color,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              if (_files.isNotEmpty)
                TextButton(
                  onPressed: () =>
                      fp.selectAll(paths: _files.map((f) => f.path)),
                  child: const Text('Select all'),
                ),
              Text(
                '${_files.length} files',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (fp.isSelectionMode)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${fp.selectedCount} selected'),
              TextButton.icon(
                onPressed: () {
                  fp.copyToClipboard();
                  Navigator.pop(context);
                },
                icon: const Icon(LucideIcons.copy),
                label: const Text('Copy'),
              ),
              TextButton(
                onPressed: () {
                  fp.copyToClipboard(move: true);
                  Navigator.pop(context);
                },
                child: const Text('Move'),
              ),
              TextButton(
                onPressed: fp.clearSelection,
                child: const Text('Cancel'),
              ),
            ],
          ),
        if (_isLoading)
          Padding(
            padding: const EdgeInsets.all(24),
            child: CircularProgressIndicator(
              color: widget.color,
              strokeWidth: 2,
            ),
          )
        else if (_files.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'No files found',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          )
        else
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: _files.length,
              itemBuilder: (_, i) {
                final file = _files[i];
                return GestureDetector(
                  onLongPress: () => fp.startSelectionMode(file.path),
                  onTap: () {
                    if (fp.isSelectionMode) {
                      fp.toggleSelection(file.path);
                    } else {
                      fp.startSelectionMode(file.path);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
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
                          fp.selectedPaths.contains(file.path)
                              ? LucideIcons.checkSquare
                              : file.icon,
                          size: 18,
                          color: widget.color,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file.name,
                                style: GlassTextStyles.bodyMedium.copyWith(
                                  color: GlassColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                file.formattedSize,
                                style: GlassTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}
