import 'package:flutter/material.dart';
import '../../services/storage_path.dart';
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
import '../widgets/file_list_tile.dart';
import '../widgets/file_grid_item.dart';
import '../widgets/breadcrumb_bar.dart';
import '../widgets/animated_gradient_bg.dart';
import 'categories_screen.dart';
import 'storage_screen.dart';
import 'recent_screen.dart';
import 'favorites_screen.dart';
import 'file_viewer_screen.dart';
import 'settings_sheet.dart';
import 'network_locations_screen.dart';
import 'trash_screen.dart';
import '../widgets/transfer_destination.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _bottomNavIndex = 3;
  bool _isSearchExpanded = false;
  final _searchController = TextEditingController();
  List<StorageLocation> _storageLocations = const [];

  @override
  void initState() {
    super.initState();
    _loadStorageLocations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStorageLocations() async {
    try {
      final locations = await FileService.getStorageDirectories();
      if (!mounted) return;
      setState(() {
        _storageLocations = locations;
      });
    } catch (e) {
      debugPrint('Error loading storage locations: $e');
    }
  }

  double _horizontalPadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < 380) return 16;
    if (width >= 700) return 28;
    return 24;
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final fileProvider = context.watch<FileProvider>();
    final theme = themeSettings.currentTheme;

    final canGoBack =
        fileProvider.isSelectionMode ||
        _bottomNavIndex != 3 ||
        (_bottomNavIndex == 0 &&
            (fileProvider.navigationHistory.isNotEmpty ||
                fileProvider.searchQuery.isNotEmpty ||
                fileProvider.categoryFilter != null));
    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (fileProvider.isSelectionMode) {
          fileProvider.clearSelection();
        } else if (_bottomNavIndex == 0 &&
            (fileProvider.navigationHistory.isNotEmpty ||
                fileProvider.searchQuery.isNotEmpty ||
                fileProvider.categoryFilter != null ||
                (fileProvider.currentPath.startsWith('/storage/emulated/0/') &&
                    fileProvider.parentPath != null))) {
          fileProvider.goBack();
        } else {
          setState(() => _bottomNavIndex = 3);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                children: [
                  _buildHeader(context, theme, fileProvider),
                  const SizedBox(height: 12),
                  if (_bottomNavIndex == 0) ...[
                    _buildStorageSelector(context, theme, fileProvider),
                    const SizedBox(height: 8),
                    _buildBreadcrumb(context, theme, fileProvider),
                    const SizedBox(height: 8),
                    _buildSearchBar(context, theme, fileProvider),
                    const SizedBox(height: 8),
                    _buildSortFilterRow(context, theme, fileProvider),
                    const SizedBox(height: 8),
                    _buildQuickFilterRow(context, theme, fileProvider),
                    if (fileProvider.lastError != null)
                      _buildErrorBanner(context, theme, fileProvider),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _buildFileList(context, theme, fileProvider),
                    ),
                  ] else if (_bottomNavIndex == 1) ...[
                    const Expanded(child: CategoriesScreen()),
                  ] else if (_bottomNavIndex == 2) ...[
                    const Expanded(child: StorageScreen()),
                  ] else if (_bottomNavIndex == 3) ...[
                    Expanded(
                      child: RecentScreen(
                        onOpenFolder: (path) {
                          fileProvider.navigateTo(path);
                          setState(() => _bottomNavIndex = 0);
                        },
                      ),
                    ),
                  ] else if (_bottomNavIndex == 4) ...[
                    Expanded(
                      child: FavoritesScreen(
                        onOpenFolder: (path) {
                          fileProvider.navigateTo(path);
                          setState(() => _bottomNavIndex = 0);
                        },
                      ),
                    ),
                  ],
                  if (fileProvider.isSelectionMode)
                    _buildSelectionBar(context, theme, fileProvider),
                  const SizedBox(height: 4),
                  _buildBottomNav(context, theme, fileProvider),
                  const _AppVersionFooter(),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton:
            _bottomNavIndex == 0 && !fileProvider.isSelectionMode
            ? fileProvider.hasClipboard
                  ? FloatingActionButton.extended(
                      onPressed: fileProvider.clipboardBusy
                          ? null
                          : () async {
                              final issue = await fileProvider.pasteClipboard();
                              if (context.mounted) {
                                _showSnack(
                                  context,
                                  issue ?? 'Transfer complete',
                                  theme,
                                );
                              }
                            },
                      icon: const Icon(LucideIcons.clipboardPaste),
                      label: Text(
                        fileProvider.clipboardBusy
                            ? 'Transferring…'
                            : 'Paste here',
                      ),
                    )
                  : _buildFab(context, theme, fileProvider)
            : null,
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: _horizontalPadding(context),
        vertical: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.gradientPrimaryToSecondary() == null
                        ? theme.primary
                        : null,
                    gradient: theme.gradientPrimaryToSecondary() == null
                        ? null
                        : LinearGradient(
                            colors: [theme.primary, theme.secondary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.secondary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    LucideIcons.folderOpen,
                    color: GlassColors.textPrimary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COLIBRY FILES',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GlassTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'FILE MANAGER',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: theme.secondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildNetworkButton(context, theme),
              const SizedBox(width: 8),
              _buildTrashButton(context, theme),
              const SizedBox(width: 8),
              _buildHeaderButton(context, theme, fp),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _buildNetworkButton(BuildContext context, ZenithThemeColors theme) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        shape: BoxShape.circle,
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: IconButton(
        tooltip: 'Network locations',
        icon: const Icon(
          LucideIcons.network,
          size: 17,
          color: GlassColors.textSecondary,
        ),
        onPressed: () {
          openNetworkStorage(context);
        },
        splashRadius: 18,
      ),
    );
  }

  Widget _buildTrashButton(BuildContext context, ZenithThemeColors theme) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        shape: BoxShape.circle,
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: IconButton(
        tooltip: 'Trash',
        icon: const Icon(
          LucideIcons.trash2,
          size: 16,
          color: GlassColors.textSecondary,
        ),
        onPressed: () => openTrash(context),
        splashRadius: 18,
      ),
    );
  }

  Widget _buildHeaderButton(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    if (fp.hasClipboard) {
      return Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.2),
          shape: BoxShape.circle,
          border: Border.all(color: theme.primary.withValues(alpha: 0.5)),
        ),
        child: IconButton(
          tooltip: 'Paste here',
          icon: Icon(
            LucideIcons.clipboardPaste,
            size: 18,
            color: theme.secondary,
          ),
          onPressed: fp.clipboardBusy
              ? null
              : () => _showPasteMenu(context, theme, fp),
          splashRadius: 18,
        ),
      );
    }
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        shape: BoxShape.circle,
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: IconButton(
        icon: const Icon(
          LucideIcons.settings,
          size: 18,
          color: GlassColors.textSecondary,
        ),
        onPressed: () => SettingsSheet.show(context),
        splashRadius: 18,
      ),
    );
  }

  Widget _buildStorageSelector(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final locations = _storageLocations;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: locations.isEmpty ? 1 : locations.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  if (locations.isEmpty) {
                    return _storagePill(
                      context,
                      theme,
                      'Internal',
                      LucideIcons.smartphone,
                      true,
                      onTap: null,
                    );
                  }
                  final loc = locations[i];
                  final active =
                      fp.currentPath == loc.path ||
                      (loc.isPrimary && fp.currentPath.contains('emulated/0'));
                  return _storagePill(
                    context,
                    theme,
                    loc.name,
                    loc.isPrimary ? LucideIcons.smartphone : LucideIcons.disc,
                    active,
                    onTap: () => fp.navigateTo(loc.path),
                  );
                },
              ),
            ),
            if (fp.parentPath != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => fp.goBack(),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: GlassColors.glassBorder),
                    ),
                    child: Icon(
                      LucideIcons.arrowUp,
                      size: 16,
                      color: theme.secondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _storagePill(
    BuildContext context,
    ZenithThemeColors theme,
    String label,
    IconData icon,
    bool active, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? theme.primary.withValues(alpha: 0.15)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? theme.primary.withValues(alpha: 0.4)
                : GlassColors.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: active ? theme.secondary : GlassColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreadcrumb(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
      child: BreadcrumbBar(
        path: fp.currentPath,
        onSegmentTap: (path) => fp.navigateTo(path),
        theme: theme,
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _buildSearchBar(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
      child: GlassContainer(
        borderRadius: 14,
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Icon(
                _isSearchExpanded ? LucideIcons.search : LucideIcons.search,
                size: 16,
                color: theme.secondary,
              ),
            ),
            Expanded(
              child: _isSearchExpanded
                  ? TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: GlassTextStyles.bodyMedium.copyWith(
                        color: GlassColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search files...',
                        hintStyle: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textMuted,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                      onChanged: (v) => fp.search(v),
                      onSubmitted: (v) => fp.searchDeep(v),
                    )
                  : GestureDetector(
                      onTap: () => setState(() => _isSearchExpanded = true),
                      child: Text(
                        'Search files...',
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textMuted,
                        ),
                      ),
                    ),
            ),
            if (_isSearchExpanded)
              InkWell(
                onTap: () {
                  _searchController.clear();
                  fp.search('');
                  setState(() => _isSearchExpanded = false);
                },
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    LucideIcons.x,
                    size: 16,
                    color: GlassColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _buildSortFilterRow(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
      child: Row(
        children: [
          _sortPill(context, theme, fp),
          const SizedBox(width: 8),
          _viewToggle(context, theme, fp),
          const SizedBox(width: 8),
          _hiddenToggle(context, theme, fp),
          const Spacer(),
          Text(
            '${fp.files.length} items',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _sortPill(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final labels = {
      SortMode.name: 'Name',
      SortMode.date: 'Date',
      SortMode.size: 'Size',
      SortMode.type: 'Type',
    };
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _showSortSheet(context, theme, fp),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              fp.sortAscending
                  ? LucideIcons.arrowUpAZ
                  : LucideIcons.arrowDownZA,
              size: 13,
              color: theme.secondary,
            ),
            const SizedBox(width: 4),
            Text(
              labels[fp.sortMode]!,
              style: GlassTextStyles.bodySmall.copyWith(
                color: theme.secondary,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _viewToggle(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => fp.setViewMode(
        fp.viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list,
      ),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Icon(
          fp.viewMode == ViewMode.list ? LucideIcons.list : LucideIcons.grid,
          size: 15,
          color: theme.secondary,
        ),
      ),
    );
  }

  Widget _hiddenToggle(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => fp.toggleHidden(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: fp.showHidden
              ? theme.primary.withValues(alpha: 0.15)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: fp.showHidden
                ? theme.primary.withValues(alpha: 0.4)
                : GlassColors.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              fp.showHidden ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 13,
              color: fp.showHidden ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 4),
            Text(
              fp.showHidden ? 'Showing' : 'Hidden',
              style: GlassTextStyles.bodySmall.copyWith(
                color: fp.showHidden ? theme.secondary : GlassColors.textMuted,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickFilterRow(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    const filters = <_QuickFilter>[
      _QuickFilter('All', LucideIcons.layoutGrid, null, Color(0xFF8A2BE2)),
      _QuickFilter(
        'Image',
        LucideIcons.image,
        FileCategory.image,
        Color(0xFF00FF88),
      ),
      _QuickFilter(
        'Video',
        LucideIcons.video,
        FileCategory.video,
        Color(0xFFFF2E93),
      ),
      _QuickFilter(
        'Audio',
        LucideIcons.music,
        FileCategory.audio,
        Color(0xFF8A2BE2),
      ),
      _QuickFilter(
        'Doc',
        LucideIcons.fileText,
        FileCategory.document,
        Color(0xFF1E88E5),
      ),
      _QuickFilter(
        'Zip',
        LucideIcons.archive,
        FileCategory.archive,
        Color(0xFFFFA500),
      ),
      _QuickFilter(
        'APK',
        LucideIcons.package,
        FileCategory.apk,
        Color(0xFF00E5FF),
      ),
    ];

    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final f = filters[i];
          final selected = fp.categoryFilter == f.category;
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => fp.setCategoryFilter(f.category),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? f.color.withValues(alpha: 0.18)
                    : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? f.color.withValues(alpha: 0.5)
                      : GlassColors.glassBorder,
                  width: selected ? 1.0 : 0.6,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    f.icon,
                    size: 12,
                    color: selected ? f.color : GlassColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    f.label,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: selected ? f.color : GlassColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _buildFileList(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    if (fp.isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: theme.secondary, strokeWidth: 2),
            const SizedBox(height: 12),
            Text('Loading...', style: GlassTextStyles.bodySmall),
          ],
        ),
      );
    }

    if (fp.lastError != null && fp.files.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.alertTriangle,
              size: 44,
              color: GlassColors.accentPink,
            ),
            const SizedBox(height: 12),
            Text(
              fp.lastError!,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => fp.refresh(),
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: const Text('Retry'),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.secondary,
                side: const BorderSide(color: GlassColors.glassBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (fp.files.isEmpty) {
      final isSearching = fp.searchQuery.isNotEmpty;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.folderOpen,
              size: 48,
              color: GlassColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              isSearching ? 'No results found' : 'Empty folder',
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: isSearching
                  ? () {
                      _searchController.clear();
                      fp.search('');
                      setState(() => _isSearchExpanded = false);
                    }
                  : () => fp.refresh(),
              icon: Icon(
                isSearching ? LucideIcons.x : LucideIcons.refreshCw,
                size: 15,
              ),
              label: Text(isSearching ? 'Clear search' : 'Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.secondary,
                side: const BorderSide(color: GlassColors.glassBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final listing = fp.files;
    if (fp.viewMode == ViewMode.grid) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760
                ? 5
                : constraints.maxWidth >= 560
                ? 4
                : constraints.maxWidth >= 400
                ? 3
                : 2;
            return GridView.builder(
              key: PageStorageKey('grid:${fp.currentPath}'),
              cacheExtent: 600,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                childAspectRatio: constraints.maxWidth < 400 ? 0.86 : 0.94,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: listing.length,
              itemBuilder: (context, index) {
                final file = listing[index];
                return FileGridItem(
                  key: ValueKey(file.path),
                  file: file,
                  theme: theme,
                  isSelected: fp.selectedPaths.contains(file.path),
                  isSelectionMode: fp.isSelectionMode,
                  onTap: () => _onFileTap(context, fp, file),
                  onLongPress: () => fp.startSelectionMode(file.path),
                );
              },
            );
          },
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _horizontalPadding(context)),
      child: ListView.builder(
        key: PageStorageKey('list:${fp.currentPath}'),
        cacheExtent: 500,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        itemCount: listing.length,
        itemBuilder: (context, index) {
          final file = listing[index];
          return FileListTile(
            key: ValueKey(file.path),
            file: file,
            theme: theme,
            isSelected: fp.selectedPaths.contains(file.path),
            isSelectionMode: fp.isSelectionMode,
            onTap: () => _onFileTap(context, fp, file),
            onLongPress: () => fp.startSelectionMode(file.path),
          );
        },
      ),
    );
  }

  Widget _buildErrorBanner(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _horizontalPadding(context),
        8,
        _horizontalPadding(context),
        0,
      ),
      child: GlassContainer(
        borderRadius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(
              LucideIcons.alertTriangle,
              size: 16,
              color: GlassColors.accentPink,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                fp.lastError!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => fp.refresh(),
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

  void _onFileTap(BuildContext context, FileProvider fp, FileItem file) {
    if (fp.isSelectionMode) {
      fp.toggleSelection(file.path);
      return;
    }
    if (file.isDirectory) {
      fp.navigateTo(file.path);
    } else {
      fp.addToRecent(file.path);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AnimatedGradientBg(
            theme: context.read<ThemeSettings>().currentTheme,
            child: FileViewerScreen(file: file),
          ),
        ),
      );
    }
  }

  Widget _buildSelectionBar(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return GlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: EdgeInsets.symmetric(
        horizontal: _horizontalPadding(context),
        vertical: 4,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            InkWell(
              onTap: () => fp.clearSelection(),
              child: const Icon(
                LucideIcons.x,
                size: 18,
                color: GlassColors.accentPink,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${fp.selectedCount}',
              style: GlassTextStyles.bodySmall.copyWith(
                color: theme.secondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            if (_bottomNavIndex == 0)
              TextButton.icon(
                onPressed: () => fp.selectAll(),
                icon: const Icon(LucideIcons.checkSquare, size: 18),
                label: const Text('Select all'),
              ),
            const SizedBox(width: 12),
            _selectionAction(LucideIcons.copy, 'Copy', theme, () {
              fp.copyToClipboard();
              _showSnack(
                context,
                'Copied. Open a folder and tap Paste here.',
                theme,
              );
            }),
            _selectionAction(LucideIcons.folderInput, 'Move to…', theme, () {
              if (fp.clipboardBusy) return;
              fp.copyToClipboard(move: true);
              showTransferDestination(
                context,
                fp,
                browseNetwork: () => openNetworkStorage(context),
              );
            }),
            _selectionAction(
              LucideIcons.trash2,
              'Trash',
              theme,
              () => _confirmDelete(context, fp, theme),
            ),
            _selectionAction(
              LucideIcons.archive,
              'Zip',
              theme,
              () => _showCompressDialog(context, fp, theme),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1);
  }

  Widget _selectionAction(
    IconData icon,
    String label,
    ZenithThemeColors theme,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: theme.secondary),
        label: Text(label),
      ),
    );
  }

  Widget _buildBottomNav(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final items = [
      {'icon': LucideIcons.clock, 'label': 'Quick access', 'index': 3},
      {'icon': LucideIcons.folder, 'label': 'Browse', 'index': 0},
      {'icon': LucideIcons.layoutGrid, 'label': 'Categories', 'index': 1},
      {'icon': LucideIcons.hardDrive, 'label': 'Storage', 'index': 2},
      {'icon': LucideIcons.star, 'label': 'Favorites', 'index': 4},
    ];

    return Container(
      decoration: BoxDecoration(
        color: GlassColors.backgroundCard.withValues(alpha: 0.95),
        border: const Border(top: BorderSide(color: GlassColors.glassBorder)),
      ),
      padding: const EdgeInsets.only(bottom: 4, top: 4),
      child: Row(
        children: List.generate(items.length, (i) {
          final index = items[i]['index'] as int;
          final selected = _bottomNavIndex == index;
          return Expanded(
            child: InkWell(
              onTap: () {
                fp.clearSelection();
                setState(() => _bottomNavIndex = index);
              },
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      items[i]['icon'] as IconData,
                      size: 20,
                      color: selected ? theme.secondary : GlassColors.textMuted,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[i]['label'] as String,
                      style: GlassTextStyles.labelSmall.copyWith(
                        fontSize: 9,
                        color: selected
                            ? theme.secondary
                            : GlassColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildFab(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 36),
      child: FloatingActionButton(
        backgroundColor: theme.primary,
        onPressed: () => _showCreateMenu(context, theme, fp),
        child: const Icon(LucideIcons.plus, color: GlassColors.textPrimary),
      ),
    );
  }

  void _showSortSheet(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final modes = [
      {'label': 'Name', 'icon': LucideIcons.arrowUpAZ, 'mode': SortMode.name},
      {'label': 'Date', 'icon': LucideIcons.calendar, 'mode': SortMode.date},
      {'label': 'Size', 'icon': LucideIcons.hardDrive, 'mode': SortMode.size},
      {'label': 'Type', 'icon': LucideIcons.fileType, 'mode': SortMode.type},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.45,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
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
                  Icon(
                    LucideIcons.arrowUpDown,
                    size: 18,
                    color: theme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'SORT BY',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: modes.length,
                itemBuilder: (_, i) {
                  final m = modes[i];
                  final selected = fp.sortMode == m['mode'];
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      fp.setSortMode(m['mode'] as SortMode);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            m['icon'] as IconData,
                            size: 18,
                            color: selected
                                ? theme.secondary
                                : GlassColors.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              m['label'] as String,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: selected
                                    ? theme.secondary
                                    : GlassColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(
                              LucideIcons.check,
                              size: 18,
                              color: theme.secondary,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: fp,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _directionChip(
                        theme,
                        'Ascending',
                        LucideIcons.arrowUpAZ,
                        fp.sortAscending,
                        () => fp.setSortAscending(true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _directionChip(
                        theme,
                        'Descending',
                        LucideIcons.arrowDownZA,
                        !fp.sortAscending,
                        () => fp.setSortAscending(false),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _directionChip(
    ZenithThemeColors theme,
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.6,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: selected ? theme.secondary : GlassColors.textMuted,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateMenu(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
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
                  Icon(LucideIcons.plus, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'CREATE NEW',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  _createMenuItem(
                    LucideIcons.folderPlus,
                    'New Folder',
                    theme,
                    () {
                      Navigator.pop(ctx);
                      _showNewFolderDialog(context, theme, fp);
                    },
                  ),
                  _createMenuItem(LucideIcons.filePlus, 'New File', theme, () {
                    Navigator.pop(ctx);
                    _showNewFileDialog(context, theme, fp);
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _createMenuItem(
    IconData icon,
    String label,
    ZenithThemeColors theme,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: GlassColors.glassBorder, width: 0.6),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: theme.secondary),
            const SizedBox(width: 12),
            Text(
              label,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showNewFolderDialog(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final controller = TextEditingController();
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
                'NEW FOLDER',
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
                  hintText: 'Folder name',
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
                  final success = await fp.createFolder(controller.text);
                  if (!context.mounted) return;
                  if (success) {
                    Navigator.pop(ctx);
                    _showSnack(context, 'Folder created', theme);
                  } else {
                    _showSnack(context, 'Could not create folder', theme);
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
                  'CREATE',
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

  void _showNewFileDialog(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    final controller = TextEditingController();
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
                'NEW FILE',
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
                  hintText: 'filename.txt',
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
                  final success = await fp.createFile(controller.text);
                  if (!context.mounted) return;
                  if (success) {
                    Navigator.pop(ctx);
                    _showSnack(context, 'File created', theme);
                  } else {
                    _showSnack(context, 'Could not create file', theme);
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
                  'CREATE',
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

  void _showPasteMenu(
    BuildContext context,
    ZenithThemeColors theme,
    FileProvider fp,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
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
                  Icon(
                    LucideIcons.clipboardPaste,
                    size: 18,
                    color: theme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CLIPBOARD',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  _createMenuItem(
                    LucideIcons.clipboardPaste,
                    'Paste here (${fp.clipboardCount})',
                    theme,
                    () async {
                      Navigator.pop(ctx);
                      final issue = await fp.pasteClipboard();
                      if (context.mounted) {
                        _showSnack(
                          context,
                          issue ?? 'Transfer complete',
                          theme,
                        );
                      }
                    },
                  ),
                  _createMenuItem(
                    LucideIcons.network,
                    'Choose network folder',
                    theme,
                    () {
                      Navigator.pop(ctx);
                      openNetworkStorage(context);
                    },
                  ),
                  _createMenuItem(LucideIcons.x, 'Clear clipboard', theme, () {
                    Navigator.pop(ctx);
                    fp.clearClipboard();
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(
    BuildContext context,
    FileProvider fp,
    ZenithThemeColors theme,
  ) {
    final retention = fp.trashRetentionDays;
    final permanent = retention <= 0;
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
                permanent
                    ? 'DELETE ${fp.selectedCount} ITEMS PERMANENTLY?'
                    : 'MOVE ${fp.selectedCount} ITEMS TO TRASH?',
                textAlign: TextAlign.center,
                style: GlassTextStyles.titleSmall.copyWith(
                  color: GlassColors.accentPink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                permanent
                    ? 'This cannot be undone.'
                    : 'They stay in the trash for $retention days.',
                style: GlassTextStyles.bodySmall,
                textAlign: TextAlign.center,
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
                        final outcome = await fp.trashSelected();
                        if (!context.mounted) return;
                        final messenger = ScaffoldMessenger.of(context);
                        messenger.hideCurrentSnackBar();
                        if (outcome.isEmpty && outcome.failed == 0) return;
                        final summary = [
                          if (outcome.trashed.isNotEmpty)
                            '${outcome.trashed.length} moved to trash',
                          if (outcome.permanentlyDeleted > 0)
                            '${outcome.permanentlyDeleted} deleted',
                          if (outcome.failed > 0) '${outcome.failed} failed',
                        ].join(' · ');
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              outcome.failed > 0 && outcome.trashed.isEmpty
                                  ? storageMessage(outcome.error ?? summary)
                                  : summary,
                            ),
                            action: outcome.trashed.isEmpty
                                ? null
                                : SnackBarAction(
                                    label: 'Undo',
                                    onPressed: () async {
                                      final restored = await fp.restoreTrash(
                                        outcome.trashed,
                                      );
                                      messenger.hideCurrentSnackBar();
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '$restored item(s) restored',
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
            ],
          ),
        ),
      ),
    );
  }

  void _showCompressDialog(
    BuildContext context,
    FileProvider fp,
    ZenithThemeColors theme,
  ) {
    final controller = TextEditingController(text: 'archive.zip');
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
                'COMPRESS TO ZIP',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'archive.zip',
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
                onPressed: () {
                  Navigator.pop(ctx);
                  fp.compressFiles(controller.text);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: Text(
                  'COMPRESS',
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

  void _showSnack(
    BuildContext context,
    String message,
    ZenithThemeColors theme,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          storageMessage(message),
          style: GlassTextStyles.bodySmall.copyWith(
            color: GlassColors.textPrimary,
          ),
        ),
        backgroundColor: GlassColors.glassWhite,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _AppVersionFooter extends StatelessWidget {
  const _AppVersionFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
          const SizedBox(width: 10),
          Text(
            'Files  \u00B7  v0.96 Beta',
            style: GlassTextStyles.labelSmall.copyWith(
              color: GlassColors.textMuted,
              fontSize: 10,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
        ],
      ),
    );
  }
}

class _QuickFilter {
  final String label;
  final IconData icon;
  final FileCategory? category;
  final Color color;

  const _QuickFilter(this.label, this.icon, this.category, this.color);
}
