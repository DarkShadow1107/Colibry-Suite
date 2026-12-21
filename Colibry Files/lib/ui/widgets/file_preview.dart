import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../services/storage_path.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:video_player/video_player.dart';

import '../../models/file_item.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

/// Embedded previews for common file types.
///
/// Preview widgets keep their own asynchronous work isolated from the file
/// browser. A broken or unsupported file therefore becomes an inline message
/// instead of taking down the viewer route.
class FilePreview extends StatelessWidget {
  final FileItem file;
  final ZenithThemeColors theme;
  final VoidCallback? onOpen;

  const FilePreview({
    super.key,
    required this.file,
    required this.theme,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    if (file.isDirectory) {
      return _PreviewSection(
        theme: theme,
        child: const _PreviewFrame(
          minHeight: 220,
          maxHeight: 300,
          child: _PreviewMessageContent(
            icon: LucideIcons.folder,
            title: 'Folder preview',
            message: 'Open this folder to browse its contents.',
          ),
        ),
      );
    }

    if (_isPdf(file)) {
      return _PreviewSection(
        theme: theme,
        child: _PdfPreview(file: file, onOpen: onOpen),
      );
    }

    switch (file.typeCategory) {
      case FileCategory.image:
        return _PreviewSection(
          theme: theme,
          child: _ImagePreview(file: file, onOpen: onOpen),
        );
      case FileCategory.video:
        return _PreviewSection(
          theme: theme,
          child: _VideoPreview(file: file, theme: theme, onOpen: onOpen),
        );
      case FileCategory.document:
        if (_isTextFile(file)) {
          return _PreviewSection(
            theme: theme,
            child: _TextPreview(file: file, onOpen: onOpen),
          );
        }
        return _GenericPreview(file: file, theme: theme, onOpen: onOpen);
      case FileCategory.audio:
      case FileCategory.archive:
      case FileCategory.apk:
      case FileCategory.other:
        return _GenericPreview(file: file, theme: theme, onOpen: onOpen);
    }
  }
}

class _PreviewSection extends StatelessWidget {
  final ZenithThemeColors theme;
  final Widget child;

  const _PreviewSection({required this.theme, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PREVIEW',
          style: GlassTextStyles.labelSmall.copyWith(
            color: theme.primary,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _PreviewFrame extends StatelessWidget {
  final Widget child;
  final double minHeight;
  final double maxHeight;

  const _PreviewFrame({
    required this.child,
    this.minHeight = 240,
    this.maxHeight = 520,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final height = math.min(
      math.max(screenHeight * 0.48, minHeight),
      maxHeight,
    );

    return SizedBox(
      width: double.infinity,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GlassColors.backgroundCard.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(20), child: child),
      ),
    );
  }
}

class _PdfPreview extends StatefulWidget {
  final FileItem file;
  final VoidCallback? onOpen;

  const _PdfPreview({required this.file, this.onOpen});

  @override
  State<_PdfPreview> createState() => _PdfPreviewState();
}

class _PdfPreviewState extends State<_PdfPreview> {
  late Future<bool> _existsFuture;

  @override
  void initState() {
    super.initState();
    _existsFuture = File(widget.file.path).exists();
  }

  @override
  void didUpdateWidget(covariant _PdfPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      _existsFuture = File(widget.file.path).exists();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PreviewFrame(
      minHeight: 360,
      maxHeight: 640,
      child: FutureBuilder<bool>(
        future: _existsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _PreviewLoading();
          }
          if (snapshot.data != true) {
            return _PreviewMessageContent(
              icon: LucideIcons.fileWarning,
              title: 'PDF unavailable',
              message:
                  'This file was moved or deleted before it could be previewed.',
              onOpen: widget.onOpen,
            );
          }
          return SfPdfViewer.file(
            File(widget.file.path),
            canShowScrollHead: true,
            enableDoubleTapZooming: true,
            pageSpacing: 8,
          );
        },
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  final FileItem file;
  final VoidCallback? onOpen;

  const _ImagePreview({required this.file, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final isSvg = file.extension == '.svg' || file.mimeType == 'image/svg+xml';
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(320, 1800)
            .toInt();

    return _PreviewFrame(
      minHeight: 220,
      maxHeight: 560,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.18),
        child: isSvg
            ? SvgPicture.file(
                File(file.path),
                fit: BoxFit.contain,
                alignment: Alignment.center,
                placeholderBuilder: (_) => const _PreviewLoading(),
              )
            : Image.file(
                File(file.path),
                fit: BoxFit.contain,
                cacheWidth: cacheWidth,
                errorBuilder: (_, _, _) => _PreviewMessageContent(
                  icon: LucideIcons.imageOff,
                  title: 'Image unavailable',
                  message: 'The image could not be decoded on this device.',
                  onOpen: onOpen,
                ),
              ),
      ),
    );
  }
}

class _VideoPreview extends StatefulWidget {
  final FileItem file;
  final ZenithThemeColors theme;
  final VoidCallback? onOpen;

  const _VideoPreview({required this.file, required this.theme, this.onOpen});

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  late final VideoPlayerController _controller;
  late final Future<void> _initializeFuture;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.file.path));
    _initializeFuture = _controller.initialize();
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return _PreviewFrame(
      minHeight: 260,
      maxHeight: 560,
      child: FutureBuilder<void>(
        future: _initializeFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _PreviewLoading();
          }
          if (snapshot.hasError || _controller.value.hasError) {
            return _PreviewMessageContent(
              icon: LucideIcons.videoOff,
              title: 'Video unavailable',
              message:
                  _controller.value.errorDescription ??
                  'This video format could not be opened.',
              onOpen: widget.onOpen,
            );
          }

          final ratio = _controller.value.aspectRatio > 0
              ? _controller.value.aspectRatio
              : 16 / 9;
          return Column(
            children: [
              Expanded(
                child: ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: ratio,
                      child: VideoPlayer(_controller),
                    ),
                  ),
                ),
              ),
              _VideoControls(controller: _controller, theme: widget.theme),
            ],
          );
        },
      ),
    );
  }
}

class _VideoControls extends StatelessWidget {
  final VideoPlayerController controller;
  final ZenithThemeColors theme;

  const _VideoControls({required this.controller, required this.theme});

  @override
  Widget build(BuildContext context) {
    final value = controller.value;
    final durationMs = value.duration.inMilliseconds;
    final positionMs = value.position.inMilliseconds.clamp(0, durationMs);
    final progress = durationMs <= 0 ? 0.0 : positionMs / durationMs;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              activeTrackColor: theme.secondary,
              thumbColor: theme.secondary,
            ),
            child: Slider(
              value: progress.toDouble(),
              onChanged: durationMs <= 0
                  ? null
                  : (next) => controller.seekTo(
                      Duration(milliseconds: (durationMs * next).round()),
                    ),
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: value.isPlaying ? 'Pause' : 'Play',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  value.isPlaying ? LucideIcons.pause : LucideIcons.play,
                  size: 18,
                  color: theme.secondary,
                ),
                onPressed: () {
                  if (value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                },
              ),
              Expanded(
                child: Text(
                  '${_formatDuration(value.position)} / ${_formatDuration(value.duration)}',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TextPreview extends StatefulWidget {
  final FileItem file;
  final VoidCallback? onOpen;

  const _TextPreview({required this.file, this.onOpen});

  @override
  State<_TextPreview> createState() => _TextPreviewState();
}

class _TextPreviewState extends State<_TextPreview> {
  late Future<String> _previewFuture;

  @override
  void initState() {
    super.initState();
    _previewFuture = _loadTextPreview(widget.file.path);
  }

  @override
  void didUpdateWidget(covariant _TextPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      _previewFuture = _loadTextPreview(widget.file.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PreviewFrame(
      minHeight: 260,
      maxHeight: 420,
      child: FutureBuilder<String>(
        future: _previewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _PreviewLoading();
          }
          if (snapshot.hasError) {
            return _PreviewMessageContent(
              icon: LucideIcons.fileWarning,
              title: 'Text preview unavailable',
              message:
                  'This file is binary, unreadable, or uses an unsupported encoding.',
              onOpen: widget.onOpen,
            );
          }

          return ColoredBox(
            color: Colors.black.withValues(alpha: 0.16),
            child: Scrollbar(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  snapshot.data ?? '',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textPrimary,
                    fontFamily: 'monospace',
                    height: 1.45,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GenericPreview extends StatelessWidget {
  final FileItem file;
  final ZenithThemeColors theme;
  final VoidCallback? onOpen;

  const _GenericPreview({required this.file, required this.theme, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final label = file.typeCategory == FileCategory.audio
        ? 'Audio file'
        : file.typeCategory == FileCategory.archive
        ? 'Archive file'
        : file.typeCategory == FileCategory.apk
        ? 'Android package'
        : 'File details';

    return _PreviewSection(
      theme: theme,
      child: _PreviewFrame(
        minHeight: 220,
        maxHeight: 340,
        child: _PreviewMessageContent(
          icon: file.icon,
          title: label,
          message: file.mimeType == 'application/octet-stream'
              ? 'No embedded preview is available for this format yet.'
              : file.mimeType,
          details:
              '${file.formattedSize}  ·  ${file.extension.isEmpty ? 'Unknown extension' : file.extension}',
          onOpen: onOpen,
        ),
      ),
    );
  }
}

class _PreviewLoading extends StatelessWidget {
  const _PreviewLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: GlassColors.accentCyan,
      ),
    );
  }
}

class _PreviewMessageContent extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? details;
  final VoidCallback? onOpen;

  const _PreviewMessageContent({
    required this.icon,
    required this.title,
    required this.message,
    this.details,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 42, color: GlassColors.textMuted),
            const SizedBox(height: 12),
            Text(
              title,
              style: GlassTextStyles.titleSmall.copyWith(
                color: GlassColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              storageMessage(message),
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
              ),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (details != null) ...[
              const SizedBox(height: 8),
              Text(
                details!,
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
            ],
            if (onOpen != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onOpen,
                icon: const Icon(LucideIcons.externalLink, size: 15),
                label: const Text('Open with another app'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: GlassColors.accentCyan,
                  side: const BorderSide(color: GlassColors.glassBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

bool _isPdf(FileItem file) {
  return file.extension == '.pdf' || file.mimeType == 'application/pdf';
}

bool _isTextFile(FileItem file) {
  if (file.mimeType.startsWith('text/')) return true;
  return const {
    '.txt',
    '.md',
    '.json',
    '.xml',
    '.csv',
    '.log',
    '.yaml',
    '.yml',
    '.ini',
    '.cfg',
    '.conf',
    '.dart',
    '.js',
    '.ts',
    '.html',
    '.css',
    '.sql',
  }.contains(file.extension);
}

Future<String> _loadTextPreview(String path) async {
  const maxBytes = 64 * 1024;
  final source = File(path);
  final bytes = <int>[];
  await for (final chunk in source.openRead(0, maxBytes)) {
    bytes.addAll(chunk);
  }
  if (bytes.contains(0)) {
    throw const FormatException('Binary file');
  }

  final text = utf8.decode(bytes, allowMalformed: true);
  final isTruncated = await source.length() > maxBytes;
  if (!isTruncated) return text.isEmpty ? '(empty file)' : text;
  return '$text\n\n… Preview truncated at 64 KB …';
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (duration.inHours > 0) {
    return '${duration.inHours}:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}
