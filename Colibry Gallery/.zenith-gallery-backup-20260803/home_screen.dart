import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../../models/media_item.dart';
import '../../services/media_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/media_grid_item.dart';
import '../widgets/masonry_grid.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/grid_size_slider.dart';
import '../widgets/glass_container.dart';
import 'viewer_screen.dart';
import 'timeline_screen.dart';
import 'album_screen.dart';
import 'favorites_screen.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _bottomIndex = 0;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only watch ThemeSettings here — GalleryProvider is watched selectively
    // inside each section to avoid rebuilding the entire screen on every
    // state change.
    final theme = context.watch<ThemeSettings>().currentTheme;

    return Selector<GalleryProvider, bool>(
      selector: (_, g) => g.permissionGranted,
      builder: (_, granted, child) {
        if (!granted) return _buildPermissionScreen(theme);
        return Selector<GalleryProvider, bool>(
          selector: (_, g) => g.loading && g.allMedia.isEmpty,
          builder: (_, showLoading, child) {
            if (showLoading) return _buildLoadingScreen(theme);
            return _buildGalleryScaffold(theme);
          },
        );
      },
    );
  }

  Widget _buildPermissionScreen(ZenithThemeColors theme) {
    return Scaffold(
      backgroundColor: theme.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.imageOff, size: 64, color: theme.secondary),
              const SizedBox(height: 24),
              Text(
                'Permission Required',
                style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Zenith Gallery needs access to your photos and videos to display your media.',
                style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'We only ask for the standard media permission — no "all files" access required.',
                style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () => context
                    .read<GalleryProvider>()
                    .requestPermission(fullAccess: false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                ),
                child: Text('Allow Photos & Videos',
                    style: GlassTextStyles.bodyMedium.copyWith(color: Colors.white)),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GlassColors.glassBorder, width: 0.5),
                ),
                child: Column(
                  children: [
                    Text(
                      'TROUBLESHOOTING',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                        letterSpacing: 1.2,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'If the system dialog does not appear, or your media is '
                      'still missing after granting access:',
                      style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => openAppSettings(),
                      child: Text(
                        'OPEN APP SETTINGS',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: theme.secondary,
                          fontSize: 11,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Note: On some devices the system indexer misses photos. '
                      'Use "Force disk scan" in the empty state to read files directly.',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: GlassColors.textMuted,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingScreen(ZenithThemeColors theme) {
    return Scaffold(
      backgroundColor: theme.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: theme.secondary),
            const SizedBox(height: 24),
            Text('Loading media...',
                style: GlassTextStyles.bodyMedium.copyWith(color: theme.secondary)),
          ],
        ),
      ),
    );
  }

  /// Extracted into a separate method so its callers don't watch
  /// [GalleryProvider] at the top level — only the sections that actually
  /// need specific values use [context.select].
  Widget _buildGalleryScaffold(ZenithThemeColors theme) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(theme),
            _buildAlbumChips(theme),
            _buildSearchBar(theme),
            _buildViewControls(theme),
            _buildStorageCard(theme),
            Expanded(child: _buildBody(theme)),
            _buildBottomNav(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ZenithThemeColors theme) {
    final total = context.select((GalleryProvider g) => g.mediaCounts.total);
    final fullAccess = context.select((GalleryProvider g) => g.fullStorageAccess);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        children: [
          Icon(LucideIcons.image, size: 22, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ZENITH GALLERY',
                    style: GlassTextStyles.titleSmall.copyWith(
                        color: theme.secondary, letterSpacing: 1.5, fontSize: 15)),
                Text('$total ITEMS · ${fullAccess ? "FULL ACCESS" : "BASIC"}',
                    style: GlassTextStyles.labelSmall.copyWith(
                        color: GlassColors.textMuted, fontSize: 9)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showSettings(theme),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              ),
              child: Icon(LucideIcons.settings, size: 18, color: theme.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumChips(ZenithThemeColors theme) {
    final currentAlbumId = context.select((GalleryProvider g) => g.currentAlbumId);
    final gallery = context.read<GalleryProvider>();
    const chips = [
      ('all', 'All', LucideIcons.layoutGrid),
      ('photos', 'Photos', LucideIcons.image),
      ('videos', 'Videos', LucideIcons.video),
      ('camera', 'Camera', LucideIcons.camera),
      ('favorites', 'Favorites', LucideIcons.heart),
      ('recent', 'Recent', LucideIcons.clock),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (id, label, icon) = chips[i];
          final isSelected = currentAlbumId == id;
          return GestureDetector(
            onTap: () => gallery.setAlbum(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? theme.primary.withValues(alpha: 0.2) : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? theme.primary : GlassColors.glassBorder,
                  width: isSelected ? 1.2 : 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14,
                      color: isSelected ? theme.secondary : GlassColors.textMuted),
                  const SizedBox(width: 6),
                  Text(label,
                      style: GlassTextStyles.bodySmall.copyWith(
                          color: isSelected ? theme.secondary : GlassColors.textMuted,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 12)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchBar(ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => context.read<GalleryProvider>().search(v),
        style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'Search media...',
          hintStyle: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textMuted),
          prefixIcon: const Icon(LucideIcons.search, size: 18, color: GlassColors.textMuted),
          filled: true,
          fillColor: GlassColors.glassWhite,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: GlassColors.glassBorder, width: 0.5),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: GlassColors.glassBorder, width: 0.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: theme.secondary, width: 1),
          ),
        ),
      ),
    );
  }

  Widget _buildViewControls(ZenithThemeColors theme) {
    final filterType = context.select((GalleryProvider g) => g.filterType);
    final gridSizeIdx = context.select((GalleryProvider g) => g.gridSize.index);
    final viewMode = context.select((GalleryProvider g) => g.viewMode);
    final gallery = context.read<GalleryProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
      child: Row(
        children: [
          FilterChipRow(
            selectedType: filterType,
            onSelected: gallery.setFilterType,
          ),
          const Spacer(),
          GridSizeSlider(
            currentIndex: gridSizeIdx,
            onChanged: (i) => gallery.setGridSize(GridSize.values[i]),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => gallery.setViewMode(
                viewMode == ViewMode.grid ? ViewMode.timeline : ViewMode.grid),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              ),
              child: Icon(
                viewMode == ViewMode.grid ? LucideIcons.list : LucideIcons.layoutGrid,
                size: 16,
                color: theme.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Lightweight storage card. Shows total size plus a thin stacked bar of
  /// images / videos / gifs. Pulls fresh stats from the service every time
  /// the visible media changes.
  Widget _buildStorageCard(ZenithThemeColors theme) {
    final isEmpty = context.select((GalleryProvider g) => g.allMedia.isEmpty);
    if (isEmpty) return const SizedBox.shrink();
    final gallery = context.read<GalleryProvider>();
    return FutureBuilder<StorageStats>(
      future: gallery.getStorageStats(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final stats = snapshot.data!;
        final total = stats.totalBytes == 0 ? 1 : stats.totalBytes;
        final imgPct = (stats.imageBytes / total).clamp(0.0, 1.0);
        final vidPct = (stats.videoBytes / total).clamp(0.0, 1.0);

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            borderRadius: 14,
            child: Row(
              children: [
                Icon(LucideIcons.hardDrive,
                    size: 16, color: theme.secondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            stats.formattedTotal,
                            style: GlassTextStyles.bodyMedium.copyWith(
                              color: GlassColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${stats.formattedImageCount} imgs · '
                            '${stats.formattedVideoCount} vids',
                            style: GlassTextStyles.bodySmall.copyWith(fontSize: 9),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Row(
                          children: [
                            Expanded(
                              flex: (imgPct * 1000).round().clamp(1, 1000),
                              child: Container(
                                height: 4,
                                color: theme.primary,
                              ),
                            ),
                            Expanded(
                              flex: (vidPct * 1000).round().clamp(1, 1000),
                              child: Container(
                                height: 4,
                                color: theme.tertiary,
                              ),
                            ),
                            if (imgPct == 0 && vidPct == 0)
                              Expanded(
                                child: Container(
                                  height: 4,
                                  color: GlassColors.glassBorder,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => _showStorageInfo(theme, stats),
                  child: const Icon(LucideIcons.info,
                      size: 14, color: GlassColors.textMuted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showStorageInfo(ZenithThemeColors theme, StorageStats stats) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassContainer(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        borderRadius: 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('STORAGE',
                style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary)),
            const SizedBox(height: 16),
            _storageRow('Images', stats.formattedImages,
                stats.formattedImageCount, theme.secondary, theme),
            const SizedBox(height: 10),
            _storageRow('Videos', stats.formattedVideos,
                stats.formattedVideoCount, theme.tertiary, theme),
            const SizedBox(height: 16),
            const Divider(color: GlassColors.glassBorder),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total',
                    style: GlassTextStyles.bodyMedium
                        .copyWith(color: GlassColors.textPrimary)),
                Text(stats.formattedTotal,
                    style: GlassTextStyles.bodyMedium.copyWith(
                        color: theme.secondary, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            if (!context.read<GalleryProvider>().fullStorageAccess)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: theme.primary.withValues(alpha: 0.3), width: 0.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(LucideIcons.folder, size: 12, color: theme.secondary),
                          const SizedBox(width: 6),
                          Text('Camera folder not fully scanned',
                              style: GlassTextStyles.bodySmall.copyWith(
                                  color: theme.secondary, fontSize: 11)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Grant "Full storage access" in settings to see every photo '
                        'in DCIM/Camera.',
                        style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _storageRow(
      String label, String size, String count, Color color, ZenithThemeColors theme) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: GlassTextStyles.bodyMedium),
        ),
        Text('$size · $count items',
            style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted)),
      ],
    );
  }

  Widget _buildBody(ZenithThemeColors theme) {
    final viewMode = context.select((GalleryProvider g) => g.viewMode);
    if (viewMode == ViewMode.timeline) {
      return const TimelineScreen();
    }

    final media = context.select((GalleryProvider g) => g.filteredMedia);
    final crossAxisCount = context.select((GalleryProvider g) => g.gridCrossAxisCount);

    if (media.isEmpty) {
      final hasAny = context.select((GalleryProvider g) => g.allMedia.isNotEmpty);
      return RefreshIndicator(
        color: theme.secondary,
        backgroundColor: GlassColors.backgroundCard,
        onRefresh: () => context.read<GalleryProvider>().refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: _buildEmptyState(theme, hasAny),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: theme.secondary,
      backgroundColor: GlassColors.backgroundCard,
      onRefresh: () => context.read<GalleryProvider>().refresh(),
      child: GridView.custom(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
        cacheExtent: 400,
        gridDelegate: MasonryGridDelegate(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
          aspectRatios: mediaAspectRatios(media),
        ),
        childrenDelegate: SliverChildBuilderDelegate(
          (context, index) {
            return RepaintBoundary(
              child: MediaGridItem(
                media: media[index],
                onTap: () => _openViewer(index, media),
                onLongPress: () {},
              ),
            );
          },
          childCount: media.length,
          addRepaintBoundaries: false,
        ),
      ),
    );
  }

  Widget _buildEmptyState(ZenithThemeColors theme, bool hasAny) {
    final lastError = context.select((GalleryProvider g) => g.lastError);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(LucideIcons.imageOff, size: 48, color: GlassColors.textMuted),
          const SizedBox(height: 16),
          Text(
            hasAny ? 'No items match your filters' : 'No media found',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            hasAny
                ? 'Try a different album or clear the search.'
                : 'Pull down to refresh, or tap retry to scan the device again.',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
          if (!hasAny) ...[
            const SizedBox(height: 20),
            _emptyAction(
              LucideIcons.refreshCw,
              'Retry scan',
              theme,
              () => context.read<GalleryProvider>().refresh(),
            ),
            const SizedBox(height: 10),
            _emptyAction(
              LucideIcons.shield,
              'Recheck permissions',
              theme,
              () => context.read<GalleryProvider>().recheckPermissions(),
            ),
            const SizedBox(height: 10),
            _emptyAction(
              LucideIcons.zap,
              'Force rescan',
              theme,
              () => context.read<GalleryProvider>().forceRescan(),
            ),
            const SizedBox(height: 10),
            _emptyAction(
              LucideIcons.hardDrive,
              'Force disk scan',
              theme,
              () => context.read<GalleryProvider>().forceDiskScan(),
            ),
            const SizedBox(height: 10),
            _emptyAction(
              LucideIcons.activity,
              'Run diagnostics',
              theme,
              () => _runDiagnostics(context, theme),
            ),
            if (lastError != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.5,
                  ),
                ),
                child: Text(
                  lastError,
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Tip: if the system permission dialog is not appearing, '
              'open Android Settings → Apps → Zenith Gallery → Permissions '
              'and enable Photos and Videos.',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
                fontSize: 10,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyAction(
      IconData icon, String label, ZenithThemeColors theme, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: theme.primary.withValues(alpha: 0.5),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: theme.secondary),
            const SizedBox(width: 8),
            Text(label,
                style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(ZenithThemeColors theme) {
    final items = [
      {'icon': LucideIcons.image, 'label': 'Gallery', 'screen': null},
      {'icon': LucideIcons.folder, 'label': 'Albums', 'screen': const AlbumScreen()},
      {'icon': LucideIcons.clock, 'label': 'Timeline', 'screen': const TimelineScreen()},
      {'icon': LucideIcons.heart, 'label': 'Favorites', 'screen': const FavoritesScreen()},
    ];

    return Container(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      decoration: BoxDecoration(
        color: GlassColors.backgroundCard.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: GlassColors.glassBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(items.length, (i) {
          final item = items[i];
          final selected = _bottomIndex == i;
          return InkWell(
            onTap: () {
              if (i == 0) {
                setState(() => _bottomIndex = 0);
                return;
              }
              final screen = item['screen'] as Widget?;
              if (screen == null) return;
              setState(() => _bottomIndex = i);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => screen,
                  fullscreenDialog: false,
                ),
              ).then((_) {
                if (mounted) setState(() => _bottomIndex = 0);
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item['icon'] as IconData, size: 20,
                      color: selected ? theme.secondary : GlassColors.textMuted),
                  const SizedBox(height: 4),
                  Text(item['label'] as String,
                      style: GlassTextStyles.labelSmall.copyWith(
                          fontSize: 9,
                          color: selected ? theme.secondary : GlassColors.textMuted)),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _runDiagnostics(
      BuildContext context, ZenithThemeColors theme) async {
    final gallery = context.read<GalleryProvider>();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: GlassColors.backgroundCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GlassColors.glassBorder, width: 0.5),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Running diagnostics...'),
            ],
          ),
        ),
      ),
    );
    final result = await gallery.service.runDiagnostics();
    if (!context.mounted) return;
    Navigator.pop(context); // dismiss spinner
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: GlassColors.backgroundCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GlassColors.glassBorder, width: 0.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.activity, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'DIAGNOSTICS',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.5,
                ),
                child: SingleChildScrollView(
                  child: Text(
                    result,
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'CLOSE',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.0,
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

  void _openViewer(int index, List<MediaItem> media) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ViewerScreen(mediaList: media, initialIndex: index)),
    );
  }

  void _showSettings(ZenithThemeColors theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const SettingsSheet(),
    );
  }
}
