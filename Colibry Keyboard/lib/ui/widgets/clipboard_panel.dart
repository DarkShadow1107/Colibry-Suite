import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/clipboard_item.dart';
import '../../models/keyboard_theme.dart';
import '../../providers/theme_provider.dart';

class ClipBoardPanel extends StatelessWidget {
  final List<ClipboardItem> items;
  final void Function(ClipboardItem item) onTap;
  final void Function(ClipboardItem item) onPin;
  final void Function(ClipboardItem item) onFavorite;
  final void Function(ClipboardItem item) onDelete;
  final VoidCallback onClear;
  final void Function(String query) onSearch;
  final String searchQuery;

  const ClipBoardPanel({
    super.key,
    required this.items,
    required this.onTap,
    required this.onPin,
    required this.onFavorite,
    required this.onDelete,
    required this.onClear,
    required this.onSearch,
    required this.searchQuery,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<KeyboardThemeProvider>().currentTheme;

    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.keyboardBackground,
        border: Border(top: BorderSide(color: theme.keyBorder, width: 0.5)),
      ),
      child: Column(
        children: [
          _buildHeader(context, theme),
          const Divider(height: 1),
          Expanded(child: _buildList(context, theme)),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, KeyboardThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Text(
            'Clipboard',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 28,
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search...',
                  hintStyle: TextStyle(
                    color: theme.clipboardItemText.withAlpha(100),
                    fontSize: 12,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                style: TextStyle(color: theme.clipboardItemText, fontSize: 12),
                onChanged: onSearch,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.delete_sweep,
              size: 18,
              color: theme.clipboardItemText.withAlpha(150),
            ),
            onPressed: onClear,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildList(BuildContext context, KeyboardThemeData theme) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'No clipboard items yet.\nCopy something to see it here.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.clipboardItemText.withAlpha(100),
            fontSize: 13,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemCount: items.length,
      separatorBuilder: (_, _) =>
          Divider(height: 1, color: theme.keyBorder.withAlpha(80)),
      itemBuilder: (context, index) {
        final item = items[index];
        final time = DateFormat('HH:mm').format(item.createdAt);
        final preview = item.text.length > 80
            ? '${item.text.substring(0, 80)}...'
            : item.text;

        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 0,
          ),
          title: Text(
            preview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: theme.clipboardItemText, fontSize: 13),
          ),
          subtitle: Text(
            '${item.isPinned ? "📌 " : ""}${item.isFavorite ? "⭐ " : ""}$time${item.sourceApp != null ? " · ${item.sourceApp}" : ""}',
            style: TextStyle(
              color: theme.clipboardItemText.withAlpha(120),
              fontSize: 10,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _smallIcon(
                item.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                theme,
                () => onPin(item),
              ),
              const SizedBox(width: 4),
              _smallIcon(
                item.isFavorite ? Icons.star : Icons.star_border,
                theme,
                () => onFavorite(item),
              ),
              const SizedBox(width: 4),
              _smallIcon(Icons.delete_outline, theme, () => onDelete(item)),
            ],
          ),
          onTap: () => onTap(item),
        );
      },
    );
  }

  Widget _smallIcon(
    IconData icon,
    KeyboardThemeData theme,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(
        icon,
        size: 16,
        color: theme.clipboardItemText.withAlpha(130),
      ),
    );
  }
}
