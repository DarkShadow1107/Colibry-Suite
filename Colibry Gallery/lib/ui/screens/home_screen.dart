import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/media_service.dart';
import '../../services/native_media_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/glass_container.dart';
import '../widgets/grid_size_slider.dart';
import '../widgets/media_grid_item.dart';
import 'album_screen.dart';
import 'favorites_screen.dart';
import 'settings_sheet.dart';
import 'timeline_screen.dart';
import 'viewer_screen.dart';

/// Main gallery surface inspired by the calm, content-first structure of
/// Samsung Gallery and Huawei Gallery, translated into Zenith glass layers.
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
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Selector<
      GalleryProvider,
      ({bool settingsReady, bool granted, bool loading, bool empty})
    >(
      selector: (_, gallery) => (
        settingsReady: gallery.settingsLoaded,
        granted: gallery.permissionGranted,
        loading: gallery.loading && gallery.allMedia.isEmpty,
        empty: gallery.allMedia.isEmpty,
      ),
      builder: (_, state, _) {
        if (!state.settingsReady || state.loading) {
          return _buildLoadingScreen(theme);
        }
        if (!state.granted) return _buildPermissionScreen(theme);
        return _buildGalleryScaffold(theme);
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
                'Your memories, in one place',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Gallery needs access to your photos and videos to build your library.',
                style: GlassTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              ElevatedButton.icon(
                onPressed: () =>
                    context.read<GalleryProvider>().requestPermission(),
                icon: const Icon(LucideIcons.image, size: 18),
                label: const Text('Allow photos & videos'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              TextButton(
                onPressed: openAppSettings,
                child: Text(
                  'OPEN APP SETTINGS',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: theme.secondary,
                  ),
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
            CircularProgressIndicator(color: theme.secondary, strokeWidth: 2),
            const SizedBox(height: 20),
            Text('Preparing your gallery…', style: GlassTextStyles.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _buildGalleryScaffold(ZenithThemeColors theme) {
    final multiSelect = context.select(
      (GalleryProvider gallery) => gallery.multiSelectMode,
    );
    final error = context.select(
      (GalleryProvider gallery) => gallery.lastError,
    );
    final truncated = context.select(
      (GalleryProvider gallery) => gallery.scanTruncated,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            multiSelect ? _buildSelectionHeader(theme) : _buildHeader(theme),
            if (!multiSelect) ...[
              _buildAlbumChips(theme),
              _buildSearchBar(theme),
              _buildViewControls(theme),
              _buildStorageCard(theme),
            ],
            if (error != null || truncated)
              _buildStatusBanner(theme, error, truncated),
            Expanded(child: _buildBody(theme)),
            _buildBottomNav(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ZenithThemeColors theme) {
    final counts = context.select(
      (GalleryProvider gallery) => gallery.mediaCounts,
    );
    final fullAccess = context.select(
      (GalleryProvider gallery) => gallery.fullStorageAccess,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: theme.gradientPrimaryToSecondary(),
              color: theme.primary,
              boxShadow: [
                BoxShadow(
                  color: theme.secondary.withValues(alpha: 0.3),
                  blurRadius: 14,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(LucideIcons.image, size: 19, color: Colors.white),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COLIBRY GALLERY',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.5,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${counts.total} ITEMS · ${fullAccess ? 'FULL ACCESS' : 'BASIC ACCESS'}',
                  style: GlassTextStyles.labelSmall.copyWith(fontSize: 9),
                ),
              ],
            ),
          ),
          if (context.select(
            (GalleryProvider gallery) => gallery.supportsTrash,
          ))
            IconButton(
              tooltip: 'Recently deleted',
              icon: Icon(LucideIcons.trash2, color: theme.secondary),
              onPressed: _showTrash,
            ),
          _headerButton(
            LucideIcons.settings,
            theme.secondary,
            () => _showSettings(),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionHeader(ZenithThemeColors theme) {
    final gallery = context.read<GalleryProvider>();
    final count = context.select((GalleryProvider g) => g.selectedMedia.length);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          _headerButton(LucideIcons.x, Colors.white, gallery.clearSelection),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count selected',
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
          ),
          _headerButton(LucideIcons.checkSquare, theme.secondary, gallery.selectAll),
          const SizedBox(width: 6),
          _headerButton(LucideIcons.share2, theme.secondary, _shareSelection),
          const SizedBox(width: 6),
          _headerButton(LucideIcons.heart, theme.secondary, _favoriteSelection),
          const SizedBox(width: 6),
          _headerButton(
            LucideIcons.trash2,
            GlassColors.accentPink,
            () => _deleteSelection(theme),
          ),
        ],
      ),
    );
  }

  Widget _headerButton(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }

  Widget _buildAlbumChips(ZenithThemeColors theme) {
    final current = context.select(
      (GalleryProvider gallery) => gallery.currentAlbumId,
    );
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
        itemBuilder: (_, index) {
          final (id, label, icon) = chips[index];
          final selected = current == id;
          return GestureDetector(
            onTap: () => gallery.setAlbum(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? theme.primary.withValues(alpha: 0.2)
                    : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? theme.primary : GlassColors.glassBorder,
                  width: selected ? 1.2 : 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: selected ? theme.secondary : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: selected ? theme.secondary : GlassColors.textMuted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 12,
                    ),
                  ),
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
      padding: const EdgeInsets.fromLTRB(24, 9, 24, 7),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          context.read<GalleryProvider>().search(value);
          setState(() {});
        },
        style: GlassTextStyles.bodyMedium.copyWith(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'Search your library',
          hintStyle: GlassTextStyles.bodyMedium.copyWith(
            color: GlassColors.textMuted,
          ),
          prefixIcon: Icon(
            LucideIcons.search,
            size: 18,
            color: theme.secondary,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    context.read<GalleryProvider>().search('');
                    setState(() {});
                  },
                  icon: const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: GlassColors.textMuted,
                  ),
                ),
          filled: true,
          fillColor: GlassColors.glassWhite,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 16,
          ),
          border: _searchBorder(GlassColors.glassBorder),
          enabledBorder: _searchBorder(GlassColors.glassBorder),
          focusedBorder: _searchBorder(theme.secondary),
        ),
      ),
    );
  }

  OutlineInputBorder _searchBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: 0.8),
  );

  Widget _buildViewControls(ZenithThemeColors theme) {
    final filter = context.select(
      (GalleryProvider gallery) => gallery.filterType,
    );
    final gridSize = context.select(
      (GalleryProvider gallery) => gallery.gridSize.index,
    );
    final viewMode = context.select(
      (GalleryProvider gallery) => gallery.viewMode,
    );
    final sort = context.select((GalleryProvider gallery) => gallery.sortOrder);
    final gallery = context.read<GalleryProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 3, 24, 7),
      child: Row(
        children: [
          Expanded(
            child: FilterChipRow(
              selectedType: filter,
              onSelected: gallery.setFilterType,
            ),
          ),
          const SizedBox(width: 8),
          _compactControl(
            icon: LucideIcons.arrowUpDown,
            label: _sortLabel(sort),
            color: theme.secondary,
            onTap: () => _showSortSheet(theme),
          ),
          const SizedBox(width: 5),
          GridSizeSlider(
            currentIndex: gridSize,
            onChanged: (index) => gallery.setGridSize(GridSize.values[index]),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => gallery.setViewMode(
              viewMode == ViewMode.grid ? ViewMode.timeline : ViewMode.grid,
            ),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              ),
              alignment: Alignment.center,
              child: Icon(
                viewMode == ViewMode.grid
                    ? LucideIcons.list
                    : LucideIcons.layoutGrid,
                size: 16,
                color: theme.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactControl({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: GlassColors.glassBorder, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: color,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sortLabel(SortOrder sort) {
    switch (sort) {
      case SortOrder.dateDesc:
        return 'Newest';
      case SortOrder.dateAsc:
        return 'Oldest';
      case SortOrder.nameAsc:
        return 'A–Z';
      case SortOrder.nameDesc:
        return 'Z–A';
      case SortOrder.sizeDesc:
        return 'Largest';
      case SortOrder.sizeAsc:
        return 'Smallest';
    }
  }

  void _showSortSheet(ZenithThemeColors theme) {
    final gallery = context.read<GalleryProvider>();
    const options = SortOrder.values;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
        decoration: BoxDecoration(
          color: theme.backgroundCard.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: theme.secondary.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'SORT LIBRARY',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            ...options.map((option) {
              final selected = gallery.sortOrder == option;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  selected ? LucideIcons.check : LucideIcons.circle,
                  size: 18,
                  color: selected ? theme.secondary : GlassColors.textMuted,
                ),
                title: Text(
                  _sortLabel(option),
                  style: GlassTextStyles.bodyMedium,
                ),
                onTap: () {
                  gallery.setSortOrder(option);
                  Navigator.pop(context);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _sheetHandle() => Container(
    width: 36,
    height: 4,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(4),
    ),
  );

  Widget _buildStorageCard(ZenithThemeColors theme) {
    final isEmpty = context.select(
      (GalleryProvider gallery) => gallery.allMedia.isEmpty,
    );
    if (isEmpty) return const SizedBox.shrink();
    final statsFuture = context.select(
      (GalleryProvider gallery) => gallery.getStorageStats(),
    );
    return FutureBuilder<StorageStats>(
      future: statsFuture,
      builder: (_, snapshot) {
        if (!snapshot.hasData) return const SizedBox(height: 4);
        final stats = snapshot.data!;
        final imageFlex = stats.totalBytes > 0
            ? ((stats.imageBytes / stats.totalBytes) * 1000).round()
            : 1;
        final videoFlex = stats.totalBytes > 0 ? 1000 - imageFlex : 1;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 1, 20, 5),
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            borderRadius: 14,
            child: Row(
              children: [
                Icon(LucideIcons.hardDrive, size: 16, color: theme.secondary),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${stats.formattedTotal} · ${stats.formattedImageCount} images · ${stats.formattedVideoCount} videos',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Row(
                          children: [
                            Expanded(
                              flex: imageFlex.clamp(1, 1000),
                              child: Container(height: 4, color: theme.primary),
                            ),
                            Expanded(
                              flex: videoFlex.clamp(1, 1000),
                              child: Container(
                                height: 4,
                                color: theme.tertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(ZenithThemeColors theme) {
    final mode = context.select((GalleryProvider gallery) => gallery.viewMode);
    if (mode == ViewMode.timeline) return const TimelineScreen();

    final media = context.select(
      (GalleryProvider gallery) => gallery.filteredMedia,
    );
    final columns = context.select(
      (GalleryProvider gallery) => gallery.gridCrossAxisCount,
    );
    if (media.isEmpty) return _buildEmptyState(theme);

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 82),
      cacheExtent: 500,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 5,
        mainAxisSpacing: 5,
        childAspectRatio: 1,
      ),
      itemCount: media.length,
      itemBuilder: (_, index) {
        final item = media[index];
        return MediaGridItem(
          media: item,
          onTap: () {
            final gallery = context.read<GalleryProvider>();
            if (gallery.multiSelectMode) {
              gallery.toggleSelection(item);
            } else {
              _openViewer(index, media);
            }
          },
          onLongPress: () =>
              context.read<GalleryProvider>().toggleSelection(item),
        );
      },
    );
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    final hasAny = context.select(
      (GalleryProvider gallery) => gallery.allMedia.isNotEmpty,
    );
    final error = context.select(
      (GalleryProvider gallery) => gallery.lastError,
    );
    return RefreshIndicator(
      color: theme.secondary,
      backgroundColor: theme.backgroundCard,
      onRefresh: () => context.read<GalleryProvider>().refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.52,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  error == null
                      ? LucideIcons.imageOff
                      : LucideIcons.alertTriangle,
                  size: 48,
                  color: error == null
                      ? theme.secondary.withValues(alpha: 0.7)
                      : GlassColors.accentPink,
                ),
                const SizedBox(height: 16),
                Text(
                  error ??
                      (hasAny ? 'Nothing matches this view' : 'No media found'),
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error != null
                      ? 'Check permissions or retry the scan.'
                      : hasAny
                      ? 'Try another album or clear the search.'
                      : 'Pull down to scan your device again.',
                  style: GlassTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
                if (!hasAny || error != null) ...[
                  const SizedBox(height: 20),
                  _emptyAction(
                    theme,
                    LucideIcons.refreshCw,
                    'Retry scan',
                    () => context.read<GalleryProvider>().refresh(),
                  ),
                  const SizedBox(height: 8),
                  _emptyAction(
                    theme,
                    LucideIcons.shield,
                    'Recheck permissions',
                    () => context.read<GalleryProvider>().recheckPermissions(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(
    ZenithThemeColors theme,
    String? error,
    bool truncated,
  ) {
    final message =
        error ??
        (truncated
            ? 'The library scan was capped; some media may be hidden.'
            : '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 5),
      child: GlassContainer(
        borderRadius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            Icon(
              error == null ? LucideIcons.info : LucideIcons.alertTriangle,
              size: 15,
              color: error == null ? theme.secondary : GlassColors.accentPink,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
            ),
            if (error != null)
              TextButton(
                onPressed: () => context.read<GalleryProvider>().refresh(),
                child: Text(
                  'RETRY',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: theme.secondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyAction(
    ZenithThemeColors theme,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.primary.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: theme.secondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(ZenithThemeColors theme) {
    final items = <({IconData icon, String label, Widget? screen})>[
      (icon: LucideIcons.image, label: 'Gallery', screen: null),
      (icon: LucideIcons.folder, label: 'Albums', screen: const AlbumScreen()),
      (
        icon: LucideIcons.clock,
        label: 'Timeline',
        screen: const TimelineScreen(),
      ),
      (
        icon: LucideIcons.heart,
        label: 'Favorites',
        screen: const FavoritesScreen(),
      ),
    ];
    return Container(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      decoration: BoxDecoration(
        color: theme.backgroundCard.withValues(alpha: 0.94),
        border: Border(
          top: BorderSide(color: theme.secondary.withValues(alpha: 0.12)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(items.length, (index) {
          final item = items[index];
          final selected = _bottomIndex == index;
          return InkWell(
            onTap: () {
              if (item.screen == null) {
                setState(() => _bottomIndex = index);
                return;
              }
              setState(() => _bottomIndex = index);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => item.screen!),
              ).then((_) {
                if (mounted) setState(() => _bottomIndex = 0);
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    item.icon,
                    size: 20,
                    color: selected ? theme.secondary : GlassColors.textMuted,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: selected ? theme.secondary : GlassColors.textMuted,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _favoriteSelection() async {
    final gallery = context.read<GalleryProvider>();
    final selection = List<MediaItem>.from(gallery.selectedMedia);
    for (final item in selection) {
      if (!gallery.isFavorite(item.id)) {
        await gallery.toggleFavorite(item.id);
      }
    }
    gallery.clearSelection();
  }

  /// Shares the selection using the same temporary files as the viewer, so
  /// nothing is left behind in storage afterwards.
  Future<void> _shareSelection() async {
    final gallery = context.read<GalleryProvider>();
    final selection = List<MediaItem>.from(gallery.selectedMedia);
    if (selection.isEmpty) return;
    final files = <XFile>[];
    final temporary = <File>[];
    try {
      for (final item in selection.take(20)) {
        final file = await gallery.service.getFile(
          item.id,
          isVideo: item.type == MediaType.video,
        );
        if (file != null && await file.exists()) {
          files.add(XFile(file.path));
          temporary.add(file);
        }
      }
      if (files.isEmpty) return;
      await Share.shareXFiles(
        files,
        text: files.length == 1 ? selection.first.name : '${files.length} items',
      );
    } catch (error) {
      debugPrint('Share selection failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to share the selection')),
      );
    } finally {
      for (final file in temporary) {
        await gallery.service.cleanupTempFile(file);
      }
    }
    gallery.clearSelection();
  }

  Future<void> _deleteSelection(ZenithThemeColors theme) async {
    final gallery = context.read<GalleryProvider>();
    final ids = gallery.selectedMedia.map((item) => item.id).toList();
    if (gallery.supportsTrash &&
        ids.isNotEmpty &&
        ids.every(NativeMediaService.canTrash)) {
      try {
        await gallery.moveToTrash(ids);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Android could not move these items to Trash.'),
            ),
          );
        }
      }
      return;
    }
    final count = gallery.selectedMedia.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        title: Text('Delete $count items?', style: GlassTextStyles.titleSmall),
        content: Text(
          'The selected items will be removed from the device.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('DELETE', style: TextStyle(color: theme.tertiary)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final result = await gallery.deleteSelected();
      if (!mounted || result.failures.isEmpty) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${result.failures.length} item(s) could not be deleted.',
          ),
        ),
      );
    }
  }

  Future<void> _showTrash() async {
    final gallery = context.read<GalleryProvider>();
    var restored = false;
    var busy = false;
    var loading = NativeMediaService.getTrash();
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, update) => SafeArea(
            child: FractionallySizedBox(
              heightFactor: .65,
              child: Column(
                children: [
                  const ListTile(
                    title: Text('Recently deleted'),
                    subtitle: Text(
                      'Android manages when items in Trash expire.',
                    ),
                  ),
                  Expanded(
                    child: FutureBuilder(
                      future: loading,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: TextButton(
                              onPressed: () => update(
                                () => loading = NativeMediaService.getTrash(),
                              ),
                              child: const Text('Could not read Trash. Retry'),
                            ),
                          );
                        }
                        final items = snapshot.data ?? [];
                        if (items.isEmpty) {
                          return const Center(child: Text('Trash is empty'));
                        }
                        return ListView.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return ListTile(
                              title: Text(item.name),
                              trailing: TextButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        update(() => busy = true);
                                        try {
                                          final changed =
                                              await NativeMediaService.setTrashed(
                                                [item.id],
                                                false,
                                              );
                                          if (changed) restored = true;
                                        } catch (_) {
                                          if (sheetContext.mounted) {
                                            ScaffoldMessenger.of(
                                              sheetContext,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Android could not restore this item.',
                                                ),
                                              ),
                                            );
                                          }
                                        } finally {
                                          if (sheetContext.mounted) {
                                            update(() {
                                              busy = false;
                                              loading =
                                                  NativeMediaService.getTrash();
                                            });
                                          } else if (restored && mounted) {
                                            await gallery.refresh();
                                          }
                                        }
                                      },
                                child: const Text('Restore'),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      if (restored && mounted) await gallery.refresh();
    }
  }

  void _openViewer(int index, List<MediaItem> media) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ViewerScreen(mediaList: media, initialIndex: index),
      ),
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const SettingsSheet(),
    );
  }
}
