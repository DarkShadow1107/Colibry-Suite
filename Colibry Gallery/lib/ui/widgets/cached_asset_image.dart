import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';

/// Fast thumbnail renderer used by all browsing grids.
///
/// MediaStore assets use the Android thumbnail API. Disk-scan assets use
/// Flutter's native file decoder with [cacheWidth] / [cacheHeight], avoiding
/// the old full-file Dart decode and JPEG re-encode path.
class CachedAssetImage extends StatefulWidget {
  final String assetId;
  final int width;
  final int height;
  final int quality;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final bool isVideo;

  const CachedAssetImage({
    super.key,
    required this.assetId,
    this.width = 256,
    this.height = 256,
    this.quality = 80,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.isVideo = false,
  });

  @override
  State<CachedAssetImage> createState() => _CachedAssetImageState();
}

class _CachedAssetImageState extends State<CachedAssetImage> {
  late Future<Uint8List?> _future;

  bool get _isDiskSourced => widget.assetId.startsWith('disk:');

  @override
  void initState() {
    super.initState();
    _future = _isDiskSourced
        ? Future<Uint8List?>.value(null)
        : _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant CachedAssetImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetId != widget.assetId ||
        oldWidget.width != widget.width ||
        oldWidget.height != widget.height ||
        oldWidget.quality != widget.quality ||
        oldWidget.isVideo != widget.isVideo) {
      _future = _isDiskSourced
          ? Future<Uint8List?>.value(null)
          : _loadThumbnail();
    }
  }

  Future<Uint8List?> _loadThumbnail() {
    // Route both native MediaStore ids and legacy photo_manager ids through
    // the service. The old widget called the native channel for every id,
    // which made fallback libraries render as empty tiles.
    return context.read<GalleryProvider>().service.getThumbnail(
      widget.assetId,
      width: widget.width,
      height: widget.height,
      quality: widget.quality,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    Widget child = _isDiskSourced
        ? _buildDiskThumbnail(theme)
        : _buildNativeThumbnail(theme);

    if (widget.borderRadius != null) {
      child = ClipRRect(borderRadius: widget.borderRadius!, child: child);
    }
    return child;
  }

  Widget _buildDiskThumbnail(ZenithThemeColors theme) {
    if (widget.isVideo) return _fallback(theme);
    final file = File(widget.assetId.substring('disk:'.length));
    return Image.file(
      file,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: widget.width,
      fit: widget.fit,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _fallback(theme),
    );
  }

  Widget _buildNativeThumbnail(ZenithThemeColors theme) {
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done) {
          return _loading(theme);
        }
        if (data == null || data.isEmpty) return _fallback(theme);

        return Image.memory(
          data,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: widget.width,
          fit: widget.fit,
          gaplessPlayback: true,
          filterQuality: FilterQuality.low,
          errorBuilder: (_, _, _) => _fallback(theme),
        );
      },
    );
  }

  Widget _loading(ZenithThemeColors theme) {
    return Container(
      color: theme.backgroundCard,
      alignment: Alignment.center,
      child: SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          color: theme.secondary,
          strokeWidth: 1.5,
        ),
      ),
    );
  }

  Widget _fallback(ZenithThemeColors theme) {
    return Container(
      color: theme.backgroundCard,
      alignment: Alignment.center,
      child: Icon(
        widget.isVideo ? LucideIcons.video : LucideIcons.imageOff,
        color: GlassColors.textMuted,
        size: (widget.width / 4).clamp(16, 40).toDouble(),
      ),
    );
  }
}
