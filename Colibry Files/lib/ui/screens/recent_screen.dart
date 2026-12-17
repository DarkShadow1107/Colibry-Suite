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
import '../widgets/animated_gradient_bg.dart';
import 'file_viewer_screen.dart';

class RecentScreen extends StatefulWidget {
  final ValueChanged<String>? onOpenFolder;
  const RecentScreen({super.key, this.onOpenFolder});

  @override
  State<RecentScreen> createState() => _RecentScreenState();
}

class _RecentScreenState extends State<RecentScreen> {
  Future<List<FileItem>>? _recentItemsFuture;
  String _recentSignature = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final paths = context.watch<FileProvider>().recentFiles;
    final signature = paths.join('\u0001');
    if (signature != _recentSignature) {
      _recentSignature = signature;
      _recentItemsFuture = _loadRecentItems(List<String>.from(paths));
    }
  }

  Future<List<FileItem>> _loadRecentItems(List<String> paths) async {
    if (paths.isEmpty) return [];
    final results = List<FileItem?>.filled(paths.length, null);
    var nextIndex = 0;

    Future<void> worker() async {
      while (nextIndex < paths.length) {
        final index = nextIndex++;
        results[index] = await FileService.getFileItem(paths[index]);
      }
    }

    final workerCount = 6.clamp(1, paths.length).toInt();
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.whereType<FileItem>().toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final fileProvider = context.watch<FileProvider>();
    final theme = themeSettings.currentTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RECENT FILES',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.primary,
                letterSpacing: 1.2,
              ),
            ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1),
            const SizedBox(height: 12),
            _buildQuickAccess(context, theme),
            const SizedBox(height: 16),
            FutureBuilder<List<FileItem>>(
              future: _recentItemsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                return _buildRecentList(
                  context,
                  theme,
                  fileProvider,
                  snapshot.data ?? const [],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccess(BuildContext context, ZenithThemeColors theme) {
    final shortcuts = [
      {
        'icon': LucideIcons.download,
        'label': 'Downloads',
        'color': const Color(0xFF00E5FF),
        'path': '/storage/emulated/0/Download',
      },
      {
        'icon': LucideIcons.camera,
        'label': 'Camera',
        'color': const Color(0xFF00FF88),
        'path': '/storage/emulated/0/DCIM',
      },
      {
        'icon': LucideIcons.music,
        'label': 'Music',
        'color': const Color(0xFF8A2BE2),
        'path': '/storage/emulated/0/Music',
      },
      {
        'icon': LucideIcons.fileText,
        'label': 'Documents',
        'color': const Color(0xFF1E88E5),
        'path': '/storage/emulated/0/Documents',
      },
    ];

    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUICK ACCESS',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: shortcuts.map((s) {
              return GestureDetector(
                onTap: () {
                  final path = s['path'] as String;
                  if (widget.onOpenFolder != null) {
                    widget.onOpenFolder!(path);
                  } else {
                    context.read<FileProvider>().navigateTo(path);
                  }
                },
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (s['color'] as Color).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (s['color'] as Color).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Icon(
                        s['icon'] as IconData,
                        size: 20,
                        color: s['color'] as Color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s['label'] as String,
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: GlassColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 500.ms, delay: 100.ms).slideY(begin: 0.05);
  }

  Widget _buildRecentList(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
    List<FileItem> loadedFiles,
  ) {
    final files = loadedFiles.where((f) => !f.isDirectory).toList();

    if (files.isEmpty) {
      return GlassContainer(
        borderRadius: 20,
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(
              LucideIcons.clock,
              size: 40,
              color: GlassColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'No recent files',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Files you open will appear here',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 500.ms, delay: 200.ms).slideY(begin: 0.05);
    }

    final grouped = _groupByDate(files);

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () =>
                fp.selectAll(paths: files.map((file) => file.path)),
            icon: const Icon(LucideIcons.checkSquare),
            label: const Text('Select all'),
          ),
        ),
        GlassContainer(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...grouped.entries.expand((entry) {
                return [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 8),
                    child: Text(
                      entry.key.toUpperCase(),
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  ...entry.value.map((file) {
                    return GestureDetector(
                      onTap: () => fp.isSelectionMode
                          ? fp.toggleSelection(file.path)
                          : _openFile(context, fp, file, theme),
                      onLongPress: () => fp.startSelectionMode(file.path),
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
                              fp.selectedPaths.contains(file.path)
                                  ? LucideIcons.checkSquare
                                  : file.icon,
                              size: 18,
                              color: file.iconColor,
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
                                    style: GlassTextStyles.bodySmall.copyWith(
                                      color: GlassColors.textMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: GlassColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ];
              }),
            ],
          ),
        ).animate().fadeIn(duration: 500.ms, delay: 200.ms).slideY(begin: 0.05),
      ],
    );
  }

  void _openFile(
    BuildContext context,
    FileProvider fp,
    FileItem file,
    ZenithThemeColors theme,
  ) {
    fp.addToRecent(file.path);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnimatedGradientBg(
          theme: theme,
          child: FileViewerScreen(file: file),
        ),
      ),
    );
  }

  Map<String, List<FileItem>> _groupByDate(List<FileItem> files) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfYesterday = startOfToday.subtract(const Duration(days: 1));
    final startOfWeek = startOfToday.subtract(Duration(days: now.weekday - 1));

    final groups = <String, List<FileItem>>{
      'Today': [],
      'Yesterday': [],
      'This Week': [],
      'Older': [],
    };

    for (final file in files) {
      final m = file.modifiedDate;
      if (m.isAfter(startOfToday)) {
        groups['Today']!.add(file);
      } else if (m.isAfter(startOfYesterday)) {
        groups['Yesterday']!.add(file);
      } else if (m.isAfter(startOfWeek)) {
        groups['This Week']!.add(file);
      } else {
        groups['Older']!.add(file);
      }
    }

    for (final list in groups.values) {
      list.sort((a, b) => b.modifiedDate.compareTo(a.modifiedDate));
    }

    return groups..removeWhere((key, value) => value.isEmpty);
  }
}
