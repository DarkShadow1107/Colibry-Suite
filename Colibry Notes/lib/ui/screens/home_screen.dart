import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/note.dart';
import '../../providers/notes_provider.dart' as np;
import '../../providers/folders_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/note_card.dart' as nc;
import '../widgets/label_chip.dart';
import 'editor_screen.dart';
import 'folders_screen.dart';
import 'labels_screen.dart';
import 'trash_screen.dart';
import 'search_screen.dart';
import 'settings_sheet.dart';
import 'word_cloud_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _bottomNavIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  bool _searchExpanded = false;
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final notesProvider = context.watch<np.NotesProvider>();
    final foldersProvider = context.watch<FoldersProvider>();
    final theme = themeSettings.currentTheme;

    if (_bottomNavIndex == 1) {
      return const FoldersScreen();
    }
    if (_bottomNavIndex == 2) {
      return const LabelsScreen();
    }
    if (_bottomNavIndex == 3) {
      return const TrashScreen();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 540;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(context, theme, notesProvider),
                      const SizedBox(height: 14),
                      _buildSearchBar(context, theme, notesProvider),
                      if (!compact) ...[
                        const SizedBox(height: 10),
                        _buildQuickCapture(context, theme),
                        const SizedBox(height: 10),
                        _buildLibraryPulse(theme, notesProvider),
                      ],
                      const SizedBox(height: 10),
                      _buildFolderChips(
                        context,
                        theme,
                        notesProvider,
                        foldersProvider,
                      ),
                      const SizedBox(height: 8),
                      _buildSortRow(context, theme, notesProvider),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _buildNotesList(context, theme, notesProvider),
                      ),
                      const SizedBox(height: 6),
                      _buildBottomNav(context, theme),
                      const SizedBox(height: 4),
                      if (!compact) const _AppVersionFooter(),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: notesProvider.isMultiSelecting
          ? null
          : _buildFAB(context, theme),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: theme.gradientPrimaryToSecondary(),
                boxShadow: [
                  BoxShadow(
                    color: theme.secondary.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.bookOpen,
                color: GlassColors.textPrimary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COLIBRY NOTES',
                  style: GlassTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                    fontSize: 18,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      'SMART NOTEPAD',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                        fontSize: 9,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: theme.secondary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        '0.96 BETA',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: theme.secondary,
                          fontSize: 7,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        Row(
          children: [
            if (notesProvider.isMultiSelecting) ...[
              _headerBtn(
                LucideIcons.x,
                () => notesProvider.clearSelection(),
                GlassColors.textSecondary,
              ),
              const SizedBox(width: 6),
              _headerBtn(
                LucideIcons.checkCircle,
                () => notesProvider.selectAll(),
                theme.secondary,
              ),
              const SizedBox(width: 6),
              _headerBtn(
                LucideIcons.pin,
                () => notesProvider.bulkPin(),
                theme.secondary,
              ),
              const SizedBox(width: 6),
              _headerBtn(
                LucideIcons.archive,
                () => notesProvider.bulkArchive(),
                theme.secondary,
              ),
              const SizedBox(width: 6),
              _headerBtn(
                LucideIcons.trash,
                () => notesProvider.bulkDelete(),
                GlassColors.accentPink,
              ),
            ] else ...[
              _headerBtn(LucideIcons.cloud, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MultiProvider(
                      providers: [
                        ChangeNotifierProvider.value(
                          value: context.read<np.NotesProvider>(),
                        ),
                        ChangeNotifierProvider.value(
                          value: context.read<ThemeSettings>(),
                        ),
                      ],
                      child: const WordCloudScreen(),
                    ),
                  ),
                );
              }, GlassColors.textSecondary),
              const SizedBox(width: 6),
              _buildSettingsButton(context, theme),
            ],
          ],
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  Widget _headerBtn(IconData icon, VoidCallback onTap, Color color) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          shape: BoxShape.circle,
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }

  Widget _buildSettingsButton(BuildContext context, ZenithThemeColors theme) {
    return GestureDetector(
      onTap: () => SettingsSheet.show(context),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          shape: BoxShape.circle,
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: const Icon(
          LucideIcons.settings,
          size: 18,
          color: GlassColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
  ) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      borderRadius: 16,
      blur: 10,
      child: Row(
        children: [
          const Icon(
            LucideIcons.search,
            size: 18,
            color: GlassColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Search notes, tags, folders...',
                hintStyle: GlassTextStyles.bodySmall,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (v) {
                // Filtering a large vault on every keystroke is wasted work;
                // the list re-filters once typing pauses.
                _searchDebounce?.cancel();
                _searchDebounce = Timer(const Duration(milliseconds: 180), () {
                  notesProvider.searchNotes(v);
                });
                setState(() {
                  _searchExpanded = v.isNotEmpty;
                });
              },
            ),
          ),
          if (_searchExpanded)
            GestureDetector(
              onTap: () {
                _searchDebounce?.cancel();
                _searchController.clear();
                notesProvider.searchNotes('');
                setState(() => _searchExpanded = false);
              },
              child: const Icon(
                LucideIcons.x,
                size: 16,
                color: GlassColors.textMuted,
              ),
            ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider.value(
                        value: context.read<np.NotesProvider>(),
                      ),
                      ChangeNotifierProvider.value(
                        value: context.read<FoldersProvider>(),
                      ),
                      ChangeNotifierProvider.value(
                        value: context.read<ThemeSettings>(),
                      ),
                    ],
                    child: const SearchScreen(),
                  ),
                ),
              );
            },
            child: Icon(
              LucideIcons.slidersHorizontal,
              size: 16,
              color: theme.secondary,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms).slideY(begin: -0.1);
  }

  Widget _buildQuickCapture(BuildContext context, ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      borderRadius: 18,
      blur: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'QUICK CAPTURE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  fontSize: 10,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                'one tap to start',
                style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _quickCaptureButton(
                  context,
                  theme,
                  Icons.edit_note_rounded,
                  'Type',
                  'Rich note',
                  () => _openEditor(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickCaptureButton(
                  context,
                  theme,
                  Icons.draw_rounded,
                  'Ink',
                  'Finger draw',
                  () => _openEditor(context, startInInk: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickCaptureButton(
                  context,
                  theme,
                  LucideIcons.checkSquare,
                  'List',
                  'Checklist',
                  () => _openEditor(context, templateName: 'Todo List'),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _quickCaptureButton(
    BuildContext context,
    ZenithThemeColors theme,
    IconData icon,
    String label,
    String caption,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.primary.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: theme.secondary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 15, color: theme.secondary),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: GlassColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodySmall.copyWith(fontSize: 9),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLibraryPulse(
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
  ) {
    final active = notesProvider.allNotes
        .where((n) => !n.isTrashed && !n.isArchived)
        .toList();
    final inkCount = active.where((n) => n.inkStrokes.isNotEmpty).length;
    final checklistCount = active.where((n) => n.isChecklist).length;
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: 16,
      blur: 12,
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 16, color: theme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Your notebook',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _pulseMetric('${active.length}', 'notes', theme),
          _pulseDivider(),
          _pulseMetric('$inkCount', 'ink', theme),
          _pulseDivider(),
          _pulseMetric('$checklistCount', 'lists', theme),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 200.ms);
  }

  Widget _pulseMetric(String value, String label, ZenithThemeColors theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: GlassTextStyles.bodySmall.copyWith(
            color: theme.secondary,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        Text(label, style: GlassTextStyles.bodySmall.copyWith(fontSize: 8)),
      ],
    );
  }

  Widget _pulseDivider() {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: GlassColors.glassBorder,
    );
  }

  void _openEditor(
    BuildContext context, {
    bool startInInk = false,
    String? templateName,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: context.read<np.NotesProvider>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<FoldersProvider>(),
            ),
            ChangeNotifierProvider.value(value: context.read<ThemeSettings>()),
          ],
          child: EditorScreen(
            startInInk: startInInk,
            templateName: templateName,
          ),
        ),
      ),
    );
  }

  Widget _buildFolderChips(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
    FoldersProvider foldersProvider,
  ) {
    final currentFolder = notesProvider.currentFolder;

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children:
            [
                  _folderChip('All', '', currentFolder.isEmpty, theme),
                  ...foldersProvider.allFolders.map(
                    (f) =>
                        _folderChip(f.name, f.id, currentFolder == f.id, theme),
                  ),
                ]
                .map(
                  (w) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: w,
                  ),
                )
                .toList(),
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 200.ms).slideX(begin: -0.05);
  }

  Widget _folderChip(
    String name,
    String id,
    bool selected,
    ZenithThemeColors theme,
  ) {
    return GestureDetector(
      onTap: () {
        context.read<np.NotesProvider>().setFolder(id);
      },
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.2)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          name,
          style: GlassTextStyles.bodySmall.copyWith(
            color: selected ? theme.secondary : GlassColors.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildSortRow(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
  ) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => _showSortMenu(context, theme, notesProvider),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GlassColors.glassBorder, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.arrowUpDown, size: 13, color: theme.secondary),
                const SizedBox(width: 4),
                Text(
                  _sortLabel(notesProvider.sortMode),
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  notesProvider.sortAscending
                      ? LucideIcons.arrowUp
                      : LucideIcons.arrowDown,
                  size: 11,
                  color: theme.secondary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            final newMode = notesProvider.viewMode == np.ViewMode.list
                ? np.ViewMode.grid
                : np.ViewMode.list;
            notesProvider.setViewMode(newMode);
          },
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: GlassColors.glassBorder, width: 0.8),
            ),
            child: Icon(
              notesProvider.viewMode == np.ViewMode.list
                  ? LucideIcons.list
                  : LucideIcons.grid,
              size: 14,
              color: GlassColors.textSecondary,
            ),
          ),
        ),
        const Spacer(),
        if (notesProvider.activeLabelFilter.isNotEmpty)
          LabelChip(
            label: notesProvider.activeLabelFilter,
            isSelected: true,
            removable: true,
            color: theme.secondary,
            onRemove: () => notesProvider.setLabelFilter(''),
          ),
      ],
    ).animate().fadeIn(duration: 400.ms, delay: 300.ms);
  }

  String _sortLabel(np.SortMode mode) {
    switch (mode) {
      case np.SortMode.dateModified:
        return 'Modified';
      case np.SortMode.dateCreated:
        return 'Created';
      case np.SortMode.title:
        return 'Title';
    }
  }

  void _showSortMenu(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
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
              'SORT BY',
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            ...np.SortMode.values.map(
              (mode) => GestureDetector(
                onTap: () {
                  notesProvider.setSortMode(mode);
                  Navigator.pop(ctx);
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: notesProvider.sortMode == mode
                        ? theme.primary.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: notesProvider.sortMode == mode
                          ? theme.primary
                          : GlassColors.glassBorder,
                      width: notesProvider.sortMode == mode ? 1.2 : 0.6,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        _sortLabel(mode),
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: notesProvider.sortMode == mode
                              ? theme.secondary
                              : GlassColors.textPrimary,
                          fontWeight: notesProvider.sortMode == mode
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      if (notesProvider.sortMode == mode)
                        Icon(
                          LucideIcons.check,
                          size: 18,
                          color: theme.secondary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () {
                notesProvider.toggleSortAscending();
                Navigator.pop(ctx);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.6,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      notesProvider.sortAscending
                          ? LucideIcons.arrowUp
                          : LucideIcons.arrowDown,
                      size: 16,
                      color: GlassColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      notesProvider.sortAscending ? 'Ascending' : 'Descending',
                      style: GlassTextStyles.bodyMedium,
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

  Widget _buildNotesList(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
  ) {
    final pinned = notesProvider.pinnedNotes;
    final all = notesProvider.pagedNotes();
    final unpinned = all.where((n) => !n.isPinned).toList();
    final isGrid = notesProvider.viewMode == np.ViewMode.grid;
    final total = notesProvider.filteredNotes.length;
    final loaded = all.length;

    if (notesProvider.filteredNotes.isEmpty) {
      return _buildEmptyState(theme);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
          notesProvider.loadMore();
        }
        return false;
      },
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          if (pinned.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(LucideIcons.pin, size: 13, color: theme.secondary),
                    const SizedBox(width: 6),
                    Text(
                      'PINNED',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isGrid)
              SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.85,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _buildNoteCard(
                    context,
                    theme,
                    notesProvider,
                    pinned[i],
                    0,
                    isGrid: true,
                  ),
                  childCount: pinned.length,
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _buildNoteCard(
                    context,
                    theme,
                    notesProvider,
                    pinned[i],
                    0,
                  ),
                  childCount: pinned.length,
                ),
              ),
            if (unpinned.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Text('OTHER NOTES', style: GlassTextStyles.labelSmall),
                ),
              ),
          ],
          if (unpinned.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: SizedBox.shrink(),
            )
          else if (isGrid)
            SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.85,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _buildNoteCard(
                  context,
                  theme,
                  notesProvider,
                  unpinned[i],
                  0,
                  isGrid: true,
                ),
                childCount: unpinned.length,
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _buildNoteCard(
                  context,
                  theme,
                  notesProvider,
                  unpinned[i],
                  0,
                ),
                childCount: unpinned.length,
              ),
            ),
          if (loaded < total)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'Loading more...',
                    style: GlassTextStyles.bodySmall,
                  ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 60)),
        ],
      ),
    );
  }

  Widget _buildNoteCard(
    BuildContext context,
    ZenithThemeColors theme,
    np.NotesProvider notesProvider,
    Note note,
    int delayMs, {
    bool isGrid = false,
  }) {
    final isSelected = notesProvider.selectedNotes.contains(note.id);

    return nc.NoteCard(
      note: note,
      viewMode: isGrid ? nc.ViewMode.grid : nc.ViewMode.list,
      isSelected: isSelected,
      isMultiSelecting: notesProvider.isMultiSelecting,
      themeColor: theme.secondary,
      onTap: () {
        if (notesProvider.isMultiSelecting) {
          notesProvider.toggleSelectNote(note.id);
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MultiProvider(
                providers: [
                  ChangeNotifierProvider.value(
                    value: context.read<np.NotesProvider>(),
                  ),
                  ChangeNotifierProvider.value(
                    value: context.read<FoldersProvider>(),
                  ),
                  ChangeNotifierProvider.value(
                    value: context.read<ThemeSettings>(),
                  ),
                ],
                child: EditorScreen(noteId: note.id),
              ),
            ),
          );
        }
      },
      onLongPress: () {
        notesProvider.toggleSelectNote(note.id);
      },
    ).animate().fadeIn(duration: 400.ms, delay: delayMs.ms).slideY(begin: 0.05);
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.fileText,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'No notes yet',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap + to create your first note',
            style: GlassTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildFAB(BuildContext context, ZenithThemeColors theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 50),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: FloatingActionButton.small(
              heroTag: 'fab-template',
              backgroundColor: theme.backgroundCard,
              onPressed: () => _openTemplatePicker(context, theme),
              child: Icon(
                LucideIcons.layoutTemplate,
                size: 16,
                color: theme.secondary,
              ),
            ),
          ),
          Container(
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
              heroTag: 'fab-main',
              backgroundColor: Colors.transparent,
              elevation: 0,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MultiProvider(
                      providers: [
                        ChangeNotifierProvider.value(
                          value: context.read<np.NotesProvider>(),
                        ),
                        ChangeNotifierProvider.value(
                          value: context.read<FoldersProvider>(),
                        ),
                        ChangeNotifierProvider.value(
                          value: context.read<ThemeSettings>(),
                        ),
                      ],
                      child: const EditorScreen(),
                    ),
                  ),
                );
              },
              child: const Icon(
                LucideIcons.plus,
                color: GlassColors.textPrimary,
                size: 26,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openTemplatePicker(BuildContext context, ZenithThemeColors theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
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
                'NEW NOTE FROM TEMPLATE',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: NoteTemplates.all.length,
                  itemBuilder: (_, i) {
                    final t = NoteTemplates.all[i];
                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MultiProvider(
                              providers: [
                                ChangeNotifierProvider.value(
                                  value: context.read<np.NotesProvider>(),
                                ),
                                ChangeNotifierProvider.value(
                                  value: context.read<FoldersProvider>(),
                                ),
                                ChangeNotifierProvider.value(
                                  value: context.read<ThemeSettings>(),
                                ),
                              ],
                              child: EditorScreen(templateName: t.name),
                            ),
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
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
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: theme.gradientPrimaryToSecondary(),
                                color: theme.isNothing ? theme.primary : null,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                LucideIcons.fileText,
                                size: 16,
                                color: GlassColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.name,
                                    style: GlassTextStyles.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    t.description,
                                    style: GlassTextStyles.bodySmall.copyWith(
                                      fontSize: 11,
                                    ),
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
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomNav(BuildContext context, ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      borderRadius: 20,
      blur: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _navItem(LucideIcons.fileText, 'Notes', 0, theme),
          _navItem(LucideIcons.folder, 'Folders', 1, theme),
          _navItem(LucideIcons.tag, 'Labels', 2, theme),
          _navItem(LucideIcons.trash2, 'Trash', 3, theme),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 400.ms).slideY(begin: 0.1);
  }

  Widget _navItem(
    IconData icon,
    String label,
    int index,
    ZenithThemeColors theme,
  ) {
    final selected = _bottomNavIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _bottomNavIndex = index),
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: GlassTextStyles.labelSmall.copyWith(
                fontSize: 9,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppVersionFooter extends StatelessWidget {
  const _AppVersionFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 14, height: 1, color: GlassColors.glassBorder),
          const SizedBox(width: 10),
          Text(
            'Notes  \u00B7  v0.96 Beta',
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
