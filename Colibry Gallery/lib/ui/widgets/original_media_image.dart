import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/media_item.dart';
import '../../providers/theme_settings.dart';
import '../../services/media_service.dart';
import '../../services/original_bytes_cache.dart';

/// Loads the source asset without resizing it first. Gallery tiles stay
/// thumbnail-backed for speed; the viewer can therefore show the original
/// file while preserving its native aspect ratio.
class OriginalMediaImage extends StatefulWidget {
  final MediaItem media;
  final MediaService mediaService;
  final BoxFit fit;

  const OriginalMediaImage({
    super.key,
    required this.media,
    required this.mediaService,
    this.fit = BoxFit.contain,
  });

  @override
  State<OriginalMediaImage> createState() => _OriginalMediaImageState();
}

class _OriginalMediaImageState extends State<OriginalMediaImage> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadCached();
  }

  @override
  void didUpdateWidget(covariant OriginalMediaImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.id != widget.media.id ||
        oldWidget.media.type != widget.media.type) {
      _future = _loadCached();
    }
  }

  Future<Uint8List?> _loadCached() {
    final key = 'original:${widget.media.id}:${widget.media.type.name}';
    return OriginalBytesCache.instance.getOrLoad(key, _load);
  }

  Future<Uint8List?> _load() {
    return widget.mediaService.getOriginalBytes(
      widget.media.id,
      isVideo: widget.media.type == MediaType.video,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final targetWidth = (MediaQuery.sizeOf(context).width * pixelRatio)
        .round()
        .clamp(256, 4096)
        .toInt();
    final targetHeight = (MediaQuery.sizeOf(context).height * pixelRatio)
        .round()
        .clamp(256, 4096)
        .toInt();

    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.backgroundCard.withValues(alpha: 0.75),
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.secondary.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: theme.secondary,
                  strokeWidth: 1.8,
                ),
              ),
            ),
          );
        }

        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return Center(
            child: Icon(
              LucideIcons.imageOff,
              color: theme.secondary.withValues(alpha: 0.7),
              size: 40,
            ),
          );
        }

        return Image(
          image: ResizeImage(
            MemoryImage(bytes),
            width: targetWidth,
            height: targetHeight,
            policy: ResizeImagePolicy.fit,
          ),
          width: double.infinity,
          height: double.infinity,
          fit: widget.fit,
          gaplessPlayback: true,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Center(
            child: Icon(
              LucideIcons.imageOff,
              color: theme.secondary.withValues(alpha: 0.7),
              size: 40,
            ),
          ),
        );
      },
    );
  }
}
