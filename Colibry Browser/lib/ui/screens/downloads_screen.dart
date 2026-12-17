import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:open_file/open_file.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/download.dart';
import '../../providers/downloads_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DownloadsController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final history = controller.all
        .where(
          (download) =>
              download.status != DownloadStatus.queued &&
              download.status != DownloadStatus.downloading &&
              download.status != DownloadStatus.completed,
        )
        .toList();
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
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Downloads', style: GlassTextStyles.titleMedium),
                        Text(
                          'Saved to app-specific storage',
                          style: GlassTextStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    color: theme.backgroundCard,
                    icon: const Icon(LucideIcons.moreVertical, size: 20),
                    onSelected: (v) {
                      if (v == 'clear_completed') controller.clearCompleted();
                      if (v == 'clear_all') controller.clearAll();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'clear_completed',
                        child: Text(
                          'Clear completed',
                          style: GlassTextStyles.bodyMedium,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'clear_all',
                        child: Text(
                          'Clear all',
                          style: TextStyle(color: GlassColors.accentPink),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: controller.all.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              LucideIcons.download,
                              size: 48,
                              color: GlassColors.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No downloads yet',
                              style: GlassTextStyles.bodyMedium,
                            ),
                          ],
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 12),
                        children: [
                          if (controller.active.isNotEmpty) ...[
                            _SectionTitle(
                              label: 'ACTIVE',
                              color: theme.primary,
                            ),
                            ...controller.active.map(
                              (d) => _DownloadTile(download: d),
                            ),
                          ],
                          if (controller.completed.isNotEmpty) ...[
                            _SectionTitle(
                              label: 'COMPLETED',
                              color: theme.primary,
                            ),
                            ...controller.completed.map(
                              (d) => _DownloadTile(download: d),
                            ),
                          ],
                          if (history.isNotEmpty) ...[
                            _SectionTitle(
                              label: 'HISTORY',
                              color: theme.primary,
                            ),
                            ...history.map((d) => _DownloadTile(download: d)),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  final DownloadItem download;
  const _DownloadTile({required this.download});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: GlassContainer(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        onTap: () async {
          if (download.status == DownloadStatus.completed) {
            await OpenFile.open(download.savedPath);
          }
        },
        child: Row(
          children: [
            Icon(_iconFor(download), size: 18, color: theme.secondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    download.filename,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: GlassColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (_isActive(download) && download.bytesTotal <= 0)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        color: theme.secondary,
                        backgroundColor: GlassColors.glassWhite,
                      ),
                    )
                  else
                    _ProgressBar(
                      value: download.progress,
                      color: theme.secondary,
                    ),
                  const SizedBox(height: 4),
                  Text(_statusText(download), style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (download.status == DownloadStatus.completed)
              IconButton(
                icon: const Icon(LucideIcons.externalLink, size: 16),
                onPressed: () => OpenFile.open(download.savedPath),
              ),
            IconButton(
              tooltip:
                  download.status == DownloadStatus.queued ||
                      download.status == DownloadStatus.downloading
                  ? 'Cancel download'
                  : 'Remove from list',
              icon: const Icon(
                LucideIcons.x,
                size: 16,
                color: GlassColors.accentPink,
              ),
              onPressed: () =>
                  context.read<DownloadsController>().remove(download.id),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(DownloadItem d) {
    if (d.mimeType == null) return LucideIcons.file;
    if (d.mimeType!.startsWith('image/')) return LucideIcons.fileImage;
    if (d.mimeType!.startsWith('video/')) return LucideIcons.fileVideo;
    if (d.mimeType!.startsWith('audio/')) return LucideIcons.music;
    if (d.mimeType!.contains('pdf')) return LucideIcons.fileText;
    if (d.mimeType!.contains('zip') || d.mimeType!.contains('compressed')) {
      return LucideIcons.fileArchive;
    }
    return LucideIcons.file;
  }

  String _statusText(DownloadItem d) {
    switch (d.status) {
      case DownloadStatus.queued:
        return 'Starting';
      case DownloadStatus.downloading:
        return d.bytesTotal > 0
            ? 'Downloading ${(d.progress * 100).toInt()}%'
            : 'Downloading · ${_fmtBytes(d.bytesDownloaded)}';
      case DownloadStatus.paused:
        return 'Paused';
      case DownloadStatus.completed:
        return 'Saved · ${_fmtBytes(d.bytesTotal)}';
      case DownloadStatus.failed:
        return d.error ?? 'Failed';
      case DownloadStatus.cancelled:
        return 'Cancelled';
    }
  }

  String _fmtBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    if (b < 1024 * 1024 * 1024) {
      return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(b / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }

  bool _isActive(DownloadItem item) =>
      item.status == DownloadStatus.queued ||
      item.status == DownloadStatus.downloading;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
    child: Text(
      label,
      style: GlassTextStyles.labelSmall.copyWith(
        color: color,
        letterSpacing: 1.4,
      ),
    ),
  );
}

class _ProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  const _ProgressBar({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
