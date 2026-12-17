import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/media_grid_item.dart';
import 'viewer_screen.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _dateKeys = <String, GlobalKey>{};

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.select(
      (ThemeSettings settings) => settings.currentTheme,
    );
    final gallery = context.watch<GalleryProvider>();
    final groups = gallery.mediaGroupedByDate;
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 520
            ? 520.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildHeader(theme, dates),
                    Expanded(
                      child: dates.isEmpty
                          ? _buildEmpty(theme)
                          : _buildTimeline(theme, gallery, groups, dates),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme, List<DateTime> dates) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 12),
          Icon(LucideIcons.clock, size: 20, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TIMELINE',
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.5,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'CHRONOLOGICAL VIEW',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          if (dates.length > 3)
            GestureDetector(
              onTap: () => _showDateJump(theme, dates),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GlassColors.glassBorder,
                    width: 0.5,
                  ),
                ),
                child: Icon(
                  LucideIcons.calendarDays,
                  size: 18,
                  color: theme.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimeline(
    ZenithThemeColors theme,
    GalleryProvider gallery,
    Map<DateTime, List<MediaItem>> groups,
    List<DateTime> dates,
  ) {
    return CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      cacheExtent: 900,
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
        for (final date in dates) ...[
          SliverToBoxAdapter(
            key: _dateKey(date),
            child: _buildDateHeader(theme, date, groups[date]?.length ?? 0),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final items = groups[date] ?? const <MediaItem>[];
                  if (index >= items.length) return null;
                  final media = items[index];
                  return RepaintBoundary(
                    key: ValueKey(media.id),
                    child: MediaGridItem(
                      media: media,
                      onTap: () => _openMedia(gallery, media),
                      onLongPress: () => gallery.toggleSelection(media),
                    ),
                  );
                },
                childCount: groups[date]?.length ?? 0,
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: false,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: gallery.gridCrossAxisCount,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
                childAspectRatio: 1,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  Widget _buildDateHeader(ZenithThemeColors theme, DateTime date, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: theme.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.primary.withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            _dateLabel(date),
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count items',
            style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }

  GlobalKey _dateKey(DateTime date) {
    final id = date.toIso8601String();
    return _dateKeys.putIfAbsent(id, GlobalKey.new);
  }

  void _openMedia(GalleryProvider gallery, MediaItem media) {
    final mediaList = gallery.filteredMedia;
    final index = mediaList.indexWhere((item) => item.id == media.id);
    if (index < 0 || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ViewerScreen(mediaList: mediaList, initialIndex: index),
      ),
    );
  }

  Widget _buildEmpty(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.clock,
            size: 48,
            color: theme.secondary.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 12),
          Text(
            'NO MEDIA',
            style: GlassTextStyles.titleSmall.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    if (diff >= 0 && diff < 7) return 'THIS WEEK';
    if (date.month < 1 || date.month > 12) return date.year.toString();
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  void _showDateJump(ZenithThemeColors theme, List<DateTime> dates) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassContainer(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        borderRadius: 20,
        constraints: const BoxConstraints(maxHeight: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'JUMP TO DATE',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: dates.length,
                itemBuilder: (_, index) {
                  final date = dates[index];
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        final key = _dateKeys[date.toIso8601String()];
                        final target = key?.currentContext;
                        if (target != null && mounted) {
                          Scrollable.ensureVisible(
                            target,
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                          );
                        }
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _dateLabel(date),
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
