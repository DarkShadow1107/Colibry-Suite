import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/file_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/trash_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/animated_gradient_bg.dart';
import '../widgets/glass_container.dart';

void openTrash(BuildContext context) {
  final theme = context.read<ThemeSettings>().currentTheme;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          AnimatedGradientBg(theme: theme, child: const TrashScreen()),
    ),
  );
}

/// Lists items moved to the trash. Each one can be restored to its original
/// folder or erased permanently.
class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  List<TrashEntry> _entries = const [];
  bool _loading = true;
  bool _busy = false;
  bool _readFailed = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    try {
      final entries = await TrashService.list(
        retentionDays: context.read<FileProvider>().trashRetentionDays,
      );
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = _readFailed = false;
      });
    } catch (error) {
      debugPrint('Could not read Trash: $error');
      if (!mounted) return;
      setState(() {
        _readFailed = true;
        _loading = false;
      });
    }
  }

  Future<void> _restore(TrashEntry entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    final restored = await TrashService.restore(entry);
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              restored == null
                  ? 'Could not restore ${entry.name}'
                  : 'Restored to $restored',
            ),
          ),
        );
      if (restored != null) {
        final provider = context.read<FileProvider>();
        provider.invalidateCache();
        provider.refresh(silent: true);
        setState(() => _entries.remove(entry));
      }
    }
    if (restored == null) await _reload();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteForever(TrashEntry entry) async {
    if (_busy) return;
    setState(() => _busy = true);
    final erased = await TrashService.deleteForever(entry);
    if (mounted && !erased) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not erase ${entry.name}')));
    }
    if (mounted && erased) setState(() => _entries.remove(entry));
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _empty() async {
    if (_busy || _entries.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF171329),
        title: const Text('Empty the trash?'),
        content: Text(
          '${_entries.length} item(s) will be permanently erased. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Empty trash'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await TrashService.empty();
    } catch (error) {
      debugPrint('Could not empty Trash: $error');
    }
    await _reload();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final retention = context.select<FileProvider, int>(
      (fp) => fp.trashRetentionDays,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Trash',
          style: GlassTextStyles.titleSmall.copyWith(
            color: GlassColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Empty trash',
            onPressed: _readFailed || _busy || _entries.isEmpty ? null : _empty,
            icon: const Icon(LucideIcons.trash2),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _readFailed
            ? Center(
                child: TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Could not read Trash. Try again'),
                ),
              )
            : _entries.isEmpty
            ? _buildEmpty(theme, retention)
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                itemCount: _entries.length + 1,
                itemBuilder: (_, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        retention <= 0
                            ? 'Deleted files are erased immediately (0-day retention).'
                            : 'Files are erased automatically after $retention days.',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: GlassColors.textMuted,
                        ),
                      ),
                    );
                  }
                  return _entryTile(_entries[index - 1], theme, retention);
                },
              ),
      ),
    );
  }

  Widget _buildEmpty(ZenithThemeColors theme, int retention) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.trash2, size: 48, color: theme.secondary),
            const SizedBox(height: 16),
            Text('Trash is empty', style: GlassTextStyles.titleSmall),
            const SizedBox(height: 8),
            Text(
              retention <= 0
                  ? 'Deleted files are erased immediately.'
                  : 'Deleted files stay here for $retention days.',
              textAlign: TextAlign.center,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 160.ms);
  }

  Widget _entryTile(TrashEntry entry, ZenithThemeColors theme, int retention) {
    final daysLeft = entry.daysLeft(retention);
    final expiry = entry.recovered
        ? 'Recovered · No expiry'
        : daysLeft <= 0
        ? 'Expires today'
        : '$daysLeft ${daysLeft == 1 ? 'day' : 'days'} left';
    return GlassContainer(
      borderRadius: 16,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: !_busy,
        leading: Icon(
          entry.isDirectory ? LucideIcons.folder : LucideIcons.file,
          color: entry.isDirectory ? const Color(0xFFFFCC00) : theme.secondary,
        ),
        title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$expiry · ${entry.formattedSize}',
              style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary),
            ),
            Text(
              entry.recovered
                  ? 'Original folder unknown · Restore to Downloads'
                  : '${_formatDate(entry.deletedAt)} · ${_displayOrigin(entry.originalPath)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
              ),
            ),
          ],
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          enabled: !_busy,
          onSelected: (value) {
            if (value == 'restore') _restore(entry);
            if (value == 'erase') _deleteForever(entry);
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'restore',
              child: Text(entry.recovered ? 'Restore to Downloads' : 'Restore'),
            ),
            const PopupMenuItem(value: 'erase', child: Text('Delete forever')),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  /// App-private paths such as `/data/user/0/<package>` cannot be browsed
  /// from a normal file manager, so they are shown as a label instead of a
  /// path that leads nowhere. The real path is kept on the entry for restoring.
  String _displayOrigin(String path) {
    final normalized = path.replaceAll('\\', '/');
    final privateRoot = RegExp(
      r'^/data/(?:user/\d+|data)/[^/]+',
    ).firstMatch(normalized);
    if (privateRoot != null) {
      final rest = normalized
          .substring(privateRoot.end)
          .replaceFirst(RegExp(r'^/+'), '');
      return rest.isEmpty ? 'Private app storage' : 'Private app storage/$rest';
    }
    if (normalized == '/storage/emulated/0') return 'Internal storage';
    if (normalized.startsWith('/storage/emulated/0/')) {
      return 'Internal storage/${normalized.substring('/storage/emulated/0/'.length)}';
    }
    return path;
  }
}
