import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/file_service.dart';
import '../../models/file_item.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/storage_bar.dart';

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  StorageInfo? _storageInfo;
  List<StorageLocation> _storageLocations = const [];
  Map<FileCategory, CategoryStats> _breakdown = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStorageInfo();
  }

  Future<void> _loadStorageInfo() async {
    StorageInfo? info;
    List<StorageLocation> locations = const [];
    try {
      info = await FileService.getStorageInfo();
    } catch (e) {
      debugPrint('Error getting storage info: $e');
    }
    try {
      locations = await FileService.getStorageDirectories();
    } catch (e) {
      debugPrint('Error getting storage directories: $e');
    }
    final fp = mounted ? context.read<FileProvider>() : null;
    Map<FileCategory, CategoryStats> breakdown = {};
    if (fp != null) {
      try {
        breakdown = await fp.getCategoryBreakdown(
          basePaths: locations.isEmpty
              ? null
              : locations.map((l) => l.path).toList(growable: false),
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _storageInfo = info;
      _storageLocations = locations;
      _breakdown = breakdown;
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

    return RefreshIndicator(
      onRefresh: _loadStorageInfo,
      color: theme.secondary,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STORAGE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.primary,
                  letterSpacing: 1.2,
                ),
              ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
              const SizedBox(height: 12),
              _buildStorageOverview(context, theme),
              const SizedBox(height: 16),
              _buildCategoryBreakdown(context, theme),
              const SizedBox(height: 16),
              _buildStorageDetails(context, theme),
              const SizedBox(height: 16),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStorageOverview(BuildContext context, ZenithThemeColors theme) {
    final info = _storageInfo;
    if (info == null) {
      return GlassContainer(
        borderRadius: 20,
        padding: const EdgeInsets.all(20),
        child: Text(
          'Unable to read storage info',
          style: GlassTextStyles.bodyMedium,
        ),
      );
    }

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'INTERNAL STORAGE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                '${(info.usedPercent * 100).toStringAsFixed(0)}% used',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: info.usedPercent > 0.9
                      ? GlassColors.accentPink
                      : theme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StorageBar(usedPercent: info.usedPercent, theme: theme),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Used', style: GlassTextStyles.bodySmall),
                  Text(
                    info.formattedUsed,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Free', style: GlassTextStyles.bodySmall),
                  Text(
                    info.formattedFree,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: GlassColors.accentMint,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Total: ${info.formattedTotal}',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 100.ms).slideY(begin: 0.05);
  }

  Widget _buildCategoryBreakdown(
    BuildContext context,
    ZenithThemeColors theme,
  ) {
    final totalBytes = _breakdown.values.fold<int>(
      0,
      (sum, cat) => sum + cat.totalSize,
    );
    final total = totalBytes == 0 ? 1 : totalBytes;

    const categories = [
      _CategoryConfig(
        'Images',
        LucideIcons.image,
        Color(0xFF00FF88),
        FileCategory.image,
      ),
      _CategoryConfig(
        'Videos',
        LucideIcons.video,
        Color(0xFFFF2E93),
        FileCategory.video,
      ),
      _CategoryConfig(
        'Audio',
        LucideIcons.music,
        Color(0xFF8A2BE2),
        FileCategory.audio,
      ),
      _CategoryConfig(
        'Documents',
        LucideIcons.fileText,
        Color(0xFF1E88E5),
        FileCategory.document,
      ),
      _CategoryConfig(
        'Archives',
        LucideIcons.archive,
        Color(0xFFFFA500),
        FileCategory.archive,
      ),
      _CategoryConfig(
        'APKs',
        LucideIcons.package,
        Color(0xFF00E5FF),
        FileCategory.apk,
      ),
    ];

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'BREAKDOWN BY TYPE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.primary,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                _formatBytes(totalBytes),
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...categories.map((cat) {
            final stats =
                _breakdown[cat.category] ??
                const CategoryStats(count: 0, totalSize: 0);
            final percent = stats.totalSize / total;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: cat.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(cat.icon, size: 16, color: cat.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              cat.name,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: GlassColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '${stats.count} files  ·  ${(percent * 100).toStringAsFixed(1)}%',
                              style: GlassTextStyles.bodySmall.copyWith(
                                color: cat.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: percent.clamp(0.0, 1.0),
                            backgroundColor: GlassColors.glassWhiteSelected,
                            valueColor: AlwaysStoppedAnimation(cat.color),
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 200.ms).slideY(begin: 0.05);
  }

  Widget _buildStorageDetails(BuildContext context, ZenithThemeColors theme) {
    final locations = _storageLocations;
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STORAGE DEVICES',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.primary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          if (locations.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No storage devices detected',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            )
          else
            ...locations.map(
              (loc) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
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
                      loc.isPrimary ? LucideIcons.smartphone : LucideIcons.disc,
                      size: 18,
                      color: theme.secondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.name,
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: GlassColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            loc.isPrimary ? 'On this device' : 'External storage',
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: GlassColors.textMuted,
                              fontSize: 10,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: GlassColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 300.ms).slideY(begin: 0.05);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

class _CategoryConfig {
  final String name;
  final IconData icon;
  final Color color;
  final FileCategory category;

  const _CategoryConfig(this.name, this.icon, this.color, this.category);
}
