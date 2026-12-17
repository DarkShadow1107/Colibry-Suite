import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/folders_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/note_card.dart' as nc;
import './editor_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _folderFilter = '';
  String _labelFilter = '';
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final notesProvider = context.watch<NotesProvider>();
    final foldersProvider = context.watch<FoldersProvider>();
    final theme = themeSettings.currentTheme;

    final query = _searchController.text.trim().toLowerCase();
    final range = _dateRange;
    final end = range?.end;
    final endExclusive = end == null
        ? null
        : DateTime(end.year, end.month, end.day + 1);
    bool matches(String text) => text.toLowerCase().contains(query);
    final results = notesProvider.allNotes.where((note) {
      if (note.isTrashed ||
          (_folderFilter.isNotEmpty && note.folderId != _folderFilter) ||
          (_labelFilter.isNotEmpty && !note.labels.contains(_labelFilter))) {
        return false;
      }
      if (range != null &&
          (note.updatedAt.isBefore(range.start) ||
              !note.updatedAt.isBefore(endExclusive!))) {
        return false;
      }
      return query.isEmpty ||
          matches(note.title) ||
          matches(note.content) ||
          note.labels.any(matches) ||
          note.checklistItems.any((item) => matches(item.text)) ||
          note.attachments.any((attachment) => matches(attachment.name));
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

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
                  const SizedBox(height: 12),
                  _buildSearchField(),
                  const SizedBox(height: 10),
                  _buildFilterChips(
                    context,
                    theme,
                    notesProvider,
                    foldersProvider,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${results.length} RESULT${results.length == 1 ? '' : 'S'}',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: results.isEmpty
                        ? _buildEmptyState(theme)
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: results.length,
                            itemBuilder: (ctx, i) => nc.NoteCard(
                              key: ValueKey(results[i].id),
                              note: results[i],
                              viewMode: nc.ViewMode.list,
                              themeColor: theme.secondary,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      EditorScreen(noteId: results[i].id),
                                ),
                              ),
                              onLongPress: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      EditorScreen(noteId: results[i].id),
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
            LucideIcons.search,
            color: GlassColors.textPrimary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'SEARCH',
          style: GlassTextStyles.titleSmall.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            fontSize: 16,
          ),
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  Widget _buildSearchField() {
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
                hintText: 'Search notes, tasks, attachments…',
                hintStyle: GlassTextStyles.bodySmall,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (_) => setState(() {}),
              autofocus: true,
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear search',
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
              icon: const Icon(
                LucideIcons.x,
                size: 16,
                color: GlassColors.textMuted,
              ),
            ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms).slideY(begin: -0.1);
  }

  Widget _buildFilterChips(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
    FoldersProvider foldersProvider,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children:
            [
                  _filterChip(
                    'All Folders',
                    _folderFilter.isEmpty,
                    () => setState(() => _folderFilter = ''),
                    theme,
                  ),
                  ...foldersProvider.allFolders.map(
                    (f) => _filterChip(
                      f.name,
                      _folderFilter == f.id,
                      () => setState(() => _folderFilter = f.id),
                      theme,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _filterChip(
                    'All Labels',
                    _labelFilter.isEmpty,
                    () => setState(() => _labelFilter = ''),
                    theme,
                  ),
                  ...notesProvider.allLabels.map(
                    (l) => _filterChip(
                      l,
                      _labelFilter == l,
                      () => setState(() => _labelFilter = l),
                      theme,
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () async {
                      final range = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                        builder: (ctx, child) => Theme(
                          data: ThemeData.dark().copyWith(
                            colorScheme: ColorScheme.dark(
                              primary: theme.secondary,
                              surface: theme.backgroundCard,
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (range != null) {
                        setState(() => _dateRange = range);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _dateRange != null
                            ? theme.primary.withValues(alpha: 0.2)
                            : GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _dateRange != null
                              ? theme.primary
                              : GlassColors.glassBorder,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.calendar,
                            size: 12,
                            color: _dateRange != null
                                ? theme.secondary
                                : GlassColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _dateRange != null
                                ? '${_dateRange!.start.month}/${_dateRange!.start.day} - ${_dateRange!.end.month}/${_dateRange!.end.day}'
                                : 'Date',
                            style: GlassTextStyles.bodySmall.copyWith(
                              color: _dateRange != null
                                  ? theme.secondary
                                  : GlassColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_dateRange != null) ...[
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => setState(() => _dateRange = null),
                      child: const Icon(
                        LucideIcons.x,
                        size: 14,
                        color: GlassColors.textMuted,
                      ),
                    ),
                  ],
                ]
                .map(
                  (w) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: w,
                  ),
                )
                .toList(),
      ),
    );
  }

  Widget _filterChip(
    String label,
    bool selected,
    VoidCallback onTap,
    ZenithThemeColors theme,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.2)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: GlassTextStyles.bodySmall.copyWith(
            color: selected ? theme.secondary : GlassColors.textSecondary,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            fontSize: 11,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.searchX,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'No results found',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text('Try different search terms', style: GlassTextStyles.bodySmall),
        ],
      ),
    );
  }
}
