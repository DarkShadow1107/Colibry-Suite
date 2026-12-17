import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/history_entry.dart';
import '../../providers/history_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _query = '';
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HistoryController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final list = _query.isEmpty ? controller.byDateGrouped() : controller.search(_query);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                      child: Text('History',
                          style: GlassTextStyles.titleMedium)),
                  if (_selected.isNotEmpty) ...[
                    IconButton(
                      icon: const Icon(LucideIcons.trash2,
                          color: GlassColors.accentPink),
                      onPressed: () async {
                        await controller.removeMany(_selected);
                        setState(() => _selected.clear());
                      },
                    ),
                  ] else ...[
                    PopupMenuButton<String>(
                      color: theme.backgroundCard,
                      icon: const Icon(LucideIcons.moreVertical, size: 20),
                      onSelected: (v) async {
                        if (v == 'clear_all') {
                          await _confirmClearAll(context, controller);
                        } else if (v == 'clear_today') {
                          await controller.clear(olderThan: DateTime.now()
                              .subtract(const Duration(days: 1)));
                        } else if (v == 'clear_week') {
                          await controller.clear(olderThan: DateTime.now()
                              .subtract(const Duration(days: 7)));
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'clear_today',
                            child: Text('Clear today',
                                style: TextStyle(color: Colors.white))),
                        const PopupMenuItem(
                            value: 'clear_week',
                            child: Text('Clear last week',
                                style: TextStyle(color: Colors.white))),
                        const PopupMenuItem(
                            value: 'clear_all',
                            child: Text('Clear all history',
                                style: TextStyle(
                                    color: GlassColors.accentPink))),
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              GlassContainer(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: TextField(
                  style: GlassTextStyles.bodyMedium
                      .copyWith(color: GlassColors.textPrimary),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'Search history',
                    hintStyle: GlassTextStyles.bodyMedium
                        .copyWith(color: GlassColors.textMuted),
                    icon: const Icon(LucideIcons.search,
                        size: 16, color: GlassColors.textMuted),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text('No history',
                            style: GlassTextStyles.bodyMedium))
                    : _HistoryList(
                        list: list,
                        selected: _selected,
                        onToggle: (id) => setState(() {
                          if (_selected.contains(id)) {
                            _selected.remove(id);
                          } else {
                            _selected.add(id);
                          }
                        }),
                        onTap: (h) => Navigator.of(context).pop(h.url),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearAll(
      BuildContext context, HistoryController c) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Clear all history?',
            style: GlassTextStyles.titleSmall),
        content: Text(
          'All history entries will be deleted from this device.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          TextButton(
            onPressed: () {
              c.clear();
              Navigator.pop(ctx);
            },
            child: const Text('CLEAR',
                style: TextStyle(
                    color: GlassColors.accentPink,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<HistoryEntry> list;
  final Set<String> selected;
  final void Function(String id) onToggle;
  final void Function(HistoryEntry) onTap;
  const _HistoryList({
    required this.list,
    required this.selected,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<HistoryEntry>>{};
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    for (final h in list) {
      final v = DateTime(h.visitedAt.year, h.visitedAt.month, h.visitedAt.day);
      String key;
      if (v == today) {
        key = 'TODAY';
      } else if (v == yesterday) {
        key = 'YESTERDAY';
      } else if (v.isAfter(today.subtract(const Duration(days: 7)))) {
        key = 'THIS WEEK';
      } else {
        key = 'EARLIER';
      }
      groups.putIfAbsent(key, () => []).add(h);
    }
    final order = ['TODAY', 'YESTERDAY', 'THIS WEEK', 'EARLIER'];
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        for (final k in order)
          if (groups[k] != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(k,
                  style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.primary, letterSpacing: 1.4)),
            ),
            ...groups[k]!.map((h) => _HistoryTile(
                  entry: h,
                  selected: selected.contains(h.id),
                  onTap: () => onTap(h),
                  onLongPress: () => onToggle(h.id),
                  onToggle: () => onToggle(h.id),
                )),
          ],
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final HistoryEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggle;
  const _HistoryTile({
    required this.entry,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            if (selected)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(LucideIcons.checkCircle,
                    size: 16, color: GlassColors.accentCyan),
              )
            else
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(LucideIcons.clock,
                    size: 16, color: GlassColors.textMuted),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                          fontWeight: FontWeight.w600)),
                  Text(entry.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            Text('${entry.visitCount}×',
                style: GlassTextStyles.bodySmall),
          ],
        ),
      ),
    );
  }
}
