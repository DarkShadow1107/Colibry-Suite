import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/bookmark.dart';
import '../../providers/bookmarks_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  String _query = '';
  String? _folder;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookmarksController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final results = _query.isEmpty
        ? (_folder == null
            ? controller.all
            : controller.byFolder(_folder!))
        : controller.search(_query);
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
                  const SizedBox(width: 4),
                  Text('Bookmarks', style: GlassTextStyles.titleMedium),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(LucideIcons.folderPlus, size: 20),
                    onPressed: _createFolder,
                    tooltip: 'New folder',
                  ),
                  PopupMenuButton<String>(
                    color: theme.backgroundCard,
                    icon: const Icon(LucideIcons.upload, size: 20),
                    onSelected: (v) async {
                      if (v == 'import') await _importBookmarks();
                      if (v == 'export') await _exportBookmarks();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'import',
                        child: Row(children: [
                          Icon(LucideIcons.download,
                              size: 14, color: GlassColors.textMuted),
                          SizedBox(width: 8),
                          Text('Import (HTML)'),
                        ]),
                      ),
                      const PopupMenuItem(
                        value: 'export',
                        child: Row(children: [
                          Icon(LucideIcons.upload,
                              size: 14, color: GlassColors.textMuted),
                          SizedBox(width: 8),
                          Text('Export (HTML)'),
                        ]),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.plus, size: 20),
                    onPressed: () => _addBookmarkDialog(),
                    tooltip: 'Add bookmark',
                  ),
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
                    hintText: 'Search bookmarks',
                    hintStyle: GlassTextStyles.bodyMedium
                        .copyWith(color: GlassColors.textMuted),
                    icon: const Icon(LucideIcons.search,
                        size: 16, color: GlassColors.textMuted),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FolderChip(
                      label: 'All',
                      selected: _folder == null,
                      onTap: () => setState(() => _folder = null),
                    ),
                    ...controller.folders.map((f) => _FolderChip(
                          label: f,
                          selected: _folder == f,
                          onTap: () => setState(() => _folder = f),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text('No bookmarks',
                            style: GlassTextStyles.bodyMedium))
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (_, i) {
                          final b = results[i];
                          return _BookmarkTile(
                            bookmark: b,
                            onTap: () {
                              Navigator.of(context).pop(b.url);
                            },
                            onEdit: () => _editDialog(b),
                            onDelete: () => controller.remove(b.id),
                            onMove: () => _moveDialog(b),
                          );
                        },
                        separatorBuilder: (_, _) =>
                            const SubtleDivider(indent: 32),
                        itemCount: results.length,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _importBookmarks() async {
    final messenger = ScaffoldMessenger.of(context);
    final bookmarks = context.read<BookmarksController>();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['html', 'htm'],
      );
      if (result == null || result.files.isEmpty) return;
      final file = File(result.files.single.path!);
      final content = await file.readAsString();
      _parseNetscapeBookmarks(content, bookmarks);
      messenger.showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Bookmarks imported successfully'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Import failed: $e'),
      ));
    }
  }

  void _parseNetscapeBookmarks(
      String html, BookmarksController bookmarks) {
    final urlRegex = RegExp(
      r'<A\s+HREF="([^"]+)"[^>]*>(.*?)</A>',
      caseSensitive: false,
      dotAll: true,
    );
    final matches = urlRegex.allMatches(html);
    for (final m in matches) {
      final url = m.group(1)?.trim() ?? '';
      final title = m.group(2)
              ?.replaceAll(RegExp(r'<[^>]*>'), '')
              .trim() ??
          url;
      if (url.isNotEmpty && !bookmarks.isBookmarked(url)) {
        bookmarks.add(url: url, title: title);
      }
    }
  }

  Future<void> _exportBookmarks() async {
    try {
      final bookmarks = context.read<BookmarksController>();
      if (bookmarks.all.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('No bookmarks to export'),
          ));
        }
        return;
      }
      final buffer = StringBuffer();
      buffer.writeln('<!DOCTYPE NETSCAPE-Bookmark-file-1>');
      buffer.writeln('<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">');
      buffer.writeln('<TITLE>Bookmarks</TITLE>');
      buffer.writeln('<H1>Bookmarks</H1>');
      buffer.writeln('<DL><p>');
      for (final b in bookmarks.all) {
        final escapedTitle = b.title.replaceAll('"', '&quot;');
        buffer.writeln(
            '    <DT><A HREF="${b.url}" ADD_DATE="${b.createdAt.millisecondsSinceEpoch ~/ 1000}">$escapedTitle</A>');
      }
      buffer.writeln('</DL><p>');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/zenith_bookmarks.html');
      await file.writeAsString(buffer.toString());
      await Share.shareXFiles([XFile(file.path)], text: 'Browser Bookmarks');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Export failed: $e'),
        ));
      }
    }
  }

  Future<void> _addBookmarkDialog() async {
    final titleC = TextEditingController();
    final urlC = TextEditingController();
    String folder = 'Bookmarks';
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        return AlertDialog(
          backgroundColor: GlassColors.backgroundCard,
          title: Text('Add bookmark', style: GlassTextStyles.titleSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleC,
                style: const TextStyle(color: GlassColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Title',
                  hintStyle: TextStyle(color: GlassColors.textMuted),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: urlC,
                style: const TextStyle(color: GlassColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'https://…',
                  hintStyle: TextStyle(color: GlassColors.textMuted),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButton<String>(
                value: folder,
                dropdownColor: GlassColors.backgroundCard,
                isExpanded: true,
                items: context
                    .read<BookmarksController>()
                    .folders
                    .map((f) =>
                        DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) => set(() => folder = v ?? folder),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('CANCEL',
                    style: TextStyle(color: GlassColors.textMuted))),
            ElevatedButton(
              onPressed: () async {
                if (urlC.text.trim().isEmpty) return;
                await context.read<BookmarksController>().add(
                      title: titleC.text.trim(),
                      url: urlC.text.trim(),
                      folder: folder,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('SAVE'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _editDialog(Bookmark b) async {
    final titleC = TextEditingController(text: b.title);
    final urlC = TextEditingController(text: b.url);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Edit bookmark', style: GlassTextStyles.titleSmall),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: titleC,
                style: const TextStyle(color: GlassColors.textPrimary)),
            const SizedBox(height: 8),
            TextField(
                controller: urlC,
                style: const TextStyle(color: GlassColors.textPrimary)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          ElevatedButton(
            onPressed: () async {
              await context
                  .read<BookmarksController>()
                  .update(b.copyWith(title: titleC.text, url: urlC.text));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  Future<void> _moveDialog(Bookmark b) async {
    String folder = b.folder;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        return AlertDialog(
          backgroundColor: GlassColors.backgroundCard,
          title: Text('Move to folder', style: GlassTextStyles.titleSmall),
          content: DropdownButton<String>(
            value: folder,
            dropdownColor: GlassColors.backgroundCard,
            isExpanded: true,
            items: context
                .read<BookmarksController>()
                .folders
                .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                .toList(),
            onChanged: (v) => set(() => folder = v ?? folder),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('CANCEL',
                    style: TextStyle(color: GlassColors.textMuted))),
            ElevatedButton(
              onPressed: () async {
                await context
                    .read<BookmarksController>()
                    .moveToFolder(b.id, folder);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('MOVE'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _createFolder() async {
    final c = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('New folder', style: GlassTextStyles.titleSmall),
        content: TextField(
          controller: c,
          style: const TextStyle(color: GlassColors.textPrimary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          ElevatedButton(
            onPressed: () {
              if (c.text.trim().isEmpty) return;
              context.read<BookmarksController>().add(
                  title: c.text.trim(),
                  url: 'about:blank',
                  folder: c.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('CREATE'),
          ),
        ],
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FolderChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? theme.primary.withValues(alpha: 0.18)
                : GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? theme.primary
                  : GlassColors.glassBorder,
              width: selected ? 1.2 : 0.6,
            ),
          ),
          child: Text(label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: selected
                    ? theme.secondary
                    : GlassColors.textSecondary,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              )),
        ),
      ),
    );
  }
}

class _BookmarkTile extends StatelessWidget {
  final Bookmark bookmark;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onMove;
  const _BookmarkTile({
    required this.bookmark,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: () => _showActions(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            const Icon(LucideIcons.bookmark,
                size: 16, color: GlassColors.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bookmark.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                          fontWeight: FontWeight.w600)),
                  Text(bookmark.url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            Text(bookmark.folder,
                style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted, fontSize: 10)),
            const SizedBox(width: 4),
            const Icon(LucideIcons.chevronRight,
                size: 14, color: GlassColors.textMuted),
          ],
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: GlassColors.backgroundCard,
      builder: (ctx) => Wrap(children: [
        ListTile(
            leading: const Icon(LucideIcons.pencil),
            title: const Text('Edit'),
            onTap: () {
              Navigator.pop(ctx);
              onEdit();
            }),
        ListTile(
            leading: const Icon(LucideIcons.folderInput),
            title: const Text('Move to folder'),
            onTap: () {
              Navigator.pop(ctx);
              onMove();
            }),
        ListTile(
            leading: const Icon(LucideIcons.share2),
            title: const Text('Share'),
            onTap: () {
              Navigator.pop(ctx);
              Share.share('${bookmark.title}\n${bookmark.url}');
            }),
        ListTile(
            leading: const Icon(LucideIcons.x,
                color: GlassColors.accentPink),
            title: const Text('Delete',
                style: TextStyle(color: GlassColors.accentPink)),
            onTap: () {
              Navigator.pop(ctx);
              onDelete();
            }),
      ]),
    );
  }
}

class SubtleDivider extends StatelessWidget {
  final double indent;
  final double endIndent;
  final double thickness;
  final Color? color;
  const SubtleDivider({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
    this.thickness = 0.6,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent, right: endIndent),
      child: Container(
        height: thickness,
        color: color ?? GlassColors.glassBorder.withValues(alpha: 0.6),
      ),
    );
  }
}
