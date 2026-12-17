import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/media_service.dart';
import '../../services/native_media_service.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/original_media_image.dart';
import '../../ui/widgets/cached_asset_image.dart';
import '../../ui/widgets/video_player_widget.dart';
import 'edit_screen.dart';
import 'media_info_screen.dart';

/// Full-screen media viewer.
///
/// The library uses fixed-format, cropped previews for a calm browsing grid.
/// This screen deliberately takes a different approach: images are loaded
/// from the original asset bytes and shown with [BoxFit.contain], so nothing
/// is cropped and the camera's native aspect ratio is retained.
class ViewerScreen extends StatefulWidget {
  final List<MediaItem> mediaList;
  final int initialIndex;

  const ViewerScreen({
    super.key,
    required this.mediaList,
    required this.initialIndex,
  });

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  late TransformationController _transformController;
  bool _showOverlay = true;
  final Map<String, Future<Uri?>> _videoSources = {};
  final Set<File> _ownedTempFiles = {};
  MediaService? _mediaService;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _transformController = TransformationController();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  }

  @override
  void dispose() {
    _disposed = true;
    _pageController.dispose();
    _transformController.dispose();
    _cleanupTempFiles();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _cleanupTempFiles() {
    final service = _mediaService;
    if (service == null) return;
    for (final file in _ownedTempFiles) {
      unawaited(service.cleanupTempFile(file));
    }
    _ownedTempFiles.clear();
  }

  void _toggleOverlay() => setState(() => _showOverlay = !_showOverlay);

  void _toggleZoom() {
    final isZoomed = _transformController.value.getMaxScaleOnAxis() > 1.15;
    _transformController.value = isZoomed
        ? Matrix4.identity()
        : (Matrix4.identity()..scaleByDouble(2.25, 2.25, 2.25, 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final gallery = context.watch<GalleryProvider>();

    if (widget.mediaList.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('No media', style: GlassTextStyles.bodyMedium),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null &&
              details.primaryVelocity! > 300) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.mediaList.length,
                onPageChanged: (index) {
                  _transformController.value = Matrix4.identity();
                  setState(() => _currentIndex = index);
                },
                itemBuilder: (context, index) {
                  return _buildMediaPage(widget.mediaList[index], gallery);
                },
              ),
            ),
            if (_showOverlay) ...[
              _buildTopBar(theme),
              _buildBottomBar(theme, gallery),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMediaPage(MediaItem media, GalleryProvider gallery) {
    if (media.type == MediaType.video) {
      if (widget.mediaList[_currentIndex].id != media.id) {
        return Center(
          child: CachedAssetImage(
            assetId: media.id,
            isVideo: true,
            fit: BoxFit.contain,
          ),
        );
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleOverlay,
        child: Center(
          child: FutureBuilder<Uri?>(
            future: _getVideoSource(media, gallery.service),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: GlassColors.accentCyan,
                  ),
                );
              }
              if (snapshot.hasError || snapshot.data == null) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.videoOff,
                      color: GlassColors.textMuted,
                      size: 42,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Unable to load this video',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _videoSources.remove(media.id);
                        setState(() {});
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                );
              }
              return VideoPlayerWidget(
                key: ValueKey(media.id),
                source: snapshot.data!,
                name: media.name,
                autoplay: gallery.videoAutoplay,
                showControls: _showOverlay,
                bottomInset: MediaQuery.paddingOf(context).bottom + 112,
                onTrimSaved: () => unawaited(gallery.refresh()),
              );
            },
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleOverlay,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        minScale: 1.0,
        maxScale: 5.0,
        boundaryMargin: const EdgeInsets.all(32),
        transformationController: _transformController,
        child: OriginalMediaImage(media: media, mediaService: gallery.service),
      ),
    );
  }

  Future<Uri?> _getVideoSource(MediaItem media, MediaService service) {
    _mediaService = service;
    return _videoSources.putIfAbsent(media.id, () async {
      if (media.id.startsWith('disk:')) {
        final file = File(media.id.substring('disk:'.length));
        return await file.exists() ? file.uri : null;
      }
      if (Platform.isAndroid && media.id.startsWith('video:')) {
        final source = await NativeMediaService.getFileUri(
          media.id,
          isVideo: true,
        );
        final uri = Uri.tryParse(source ?? '');
        if (uri != null && uri.scheme == 'content') return uri;
      }

      final file = await service.getFile(media.id, isVideo: true);
      if (file == null) return null;
      final isOwnedTemp = file.path.contains('zenith_share_');
      if (isOwnedTemp) {
        if (_disposed) {
          await service.cleanupTempFile(file);
        } else {
          _ownedTempFiles.add(file);
        }
      }
      return file.uri;
    });
  }

  Widget _buildTopBar(ZenithThemeColors theme) {
    final media = widget.mediaList[_currentIndex];
    final dimensions = media.width > 0 && media.height > 0
        ? '${media.width} × ${media.height}'
        : media.extension.toUpperCase();
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          12,
          MediaQuery.of(context).padding.top + 6,
          12,
          18,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.88),
              Colors.black.withValues(alpha: 0.34),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _roundViewerButton(
              LucideIcons.x,
              Colors.white,
              () => Navigator.pop(context),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    media.name,
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${DateFormat('MMM d, y · HH:mm').format(media.modifiedDate)} · $dimensions',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            _roundViewerButton(
              LucideIcons.moreVertical,
              theme.secondary,
              () => _showMoreActions(theme, media),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  Widget _buildBottomBar(ZenithThemeColors theme, GalleryProvider gallery) {
    final media = widget.mediaList[_currentIndex];
    final actionColor = theme.secondary;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 8,
          right: 8,
          top: 24,
          bottom: MediaQuery.of(context).padding.bottom + 10,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.92),
              Colors.black.withValues(alpha: 0.56),
              Colors.transparent,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_currentIndex + 1} / ${widget.mediaList.length}',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: Colors.white70,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: theme.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    media.type == MediaType.video ? 'VIDEO' : 'ORIGINAL',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: actionColor,
                      fontSize: 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _viewerAction(
                  LucideIcons.share2,
                  Colors.white,
                  'Share',
                  () => _shareMedia(media, gallery, theme),
                ),
                if (media.type != MediaType.video)
                  _viewerAction(
                    LucideIcons.slidersHorizontal,
                    Colors.white,
                    'Edit',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditScreen(media: media),
                      ),
                    ),
                  ),
                _viewerAction(
                  LucideIcons.heart,
                  media.isFavorite ? GlassColors.accentPink : Colors.white,
                  media.isFavorite ? 'Loved' : 'Favorite',
                  () async {
                    await gallery.toggleFavorite(media.id);
                    if (mounted) setState(() {});
                  },
                ),
                _viewerAction(
                  LucideIcons.info,
                  Colors.white,
                  'Details',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MediaInfoScreen(media: media),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  Widget _roundViewerButton(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.38),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }

  Widget _viewerAction(
    IconData icon,
    Color color,
    String label,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 5),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 9,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareMedia(
    MediaItem media,
    GalleryProvider gallery,
    ZenithThemeColors theme,
  ) async {
    File? file;
    try {
      file = await gallery.service.getFile(
        media.id,
        isVideo: media.type == MediaType.video,
      );
      if (file == null || !await file.exists()) return;
      await Share.shareXFiles([XFile(file.path)], text: media.name);
    } catch (e) {
      debugPrint('Share failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Unable to share this item'),
          backgroundColor: theme.backgroundCard,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (file != null) await gallery.service.cleanupTempFile(file);
    }
  }

  void _showMoreActions(ZenithThemeColors theme, MediaItem media) {
    final gallery = context.read<GalleryProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            color: theme.backgroundCard.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.secondary.withValues(alpha: 0.22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(
                  gallery.hiddenIds.contains(media.id)
                      ? LucideIcons.eye
                      : LucideIcons.eyeOff,
                  color: theme.secondary,
                ),
                title: Text(
                  gallery.hiddenIds.contains(media.id)
                      ? 'Show in gallery'
                      : 'Hide from gallery',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: Colors.white,
                  ),
                ),
                onTap: () {
                  if (gallery.hiddenIds.contains(media.id)) {
                    gallery.unhideMedia(media.id);
                  } else {
                    gallery.hideMedia(media.id);
                  }
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(
                  LucideIcons.trash2,
                  color: GlassColors.accentPink,
                ),
                title: Text(
                  gallery.supportsTrash && NativeMediaService.canTrash(media.id)
                      ? 'Move to Trash'
                      : 'Delete permanently',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.accentPink,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  if (gallery.supportsTrash &&
                      NativeMediaService.canTrash(media.id)) {
                    unawaited(_trash(media));
                    return;
                  }
                  _showDeleteConfirm(media, theme);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _trash(MediaItem media) async {
    try {
      final moved = await context.read<GalleryProvider>().moveToTrash([
        media.id,
      ]);
      if (mounted && moved) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Android could not move this item to Trash.'),
          ),
        );
      }
    }
  }

  void _showDeleteConfirm(MediaItem media, ZenithThemeColors theme) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: theme.secondary.withValues(alpha: 0.2)),
        ),
        title: Text(
          'Delete this item?',
          style: GlassTextStyles.titleSmall.copyWith(
            color: GlassColors.accentPink,
          ),
        ),
        content: Text(
          '"${media.name}" will be removed from the device.',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('CANCEL', style: GlassTextStyles.labelSmall),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final gallery = context.read<GalleryProvider>();
              final result = await gallery.deleteMediaById(media.id);
              if (!mounted) return;
              if (result.allSucceeded) {
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${result.failures.length} item(s) could not be deleted.',
                    ),
                  ),
                );
              }
            },
            child: Text(
              'DELETE',
              style: GlassTextStyles.labelSmall.copyWith(
                color: GlassColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
