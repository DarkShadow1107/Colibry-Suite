import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/media_item.dart';
import '../../providers/theme_settings.dart';
import '../../providers/gallery_provider.dart';
import '../../services/native_media_service.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/cached_asset_image.dart';
import '../../ui/widgets/video_player_widget.dart';
import '../screens/media_info_screen.dart';
import '../screens/edit_screen.dart';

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
  bool _showOverlay = true;
  double _scale = 1.0;
  File? _tempVideoFile;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _cleanupTempVideo();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _cleanupTempVideo() {
    final temp = _tempVideoFile;
    _tempVideoFile = null;
    if (temp == null) return;
    temp.exists().then((exists) {
      if (exists) {
        try {
          temp.delete();
        } catch (_) {}
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final gallery = context.watch<GalleryProvider>();
    final theme = themeSettings.currentTheme;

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
          if (details.primaryVelocity != null && details.primaryVelocity! > 300) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.mediaList.length,
              onPageChanged: (i) {
                setState(() {
                  _currentIndex = i;
                  _scale = 1.0;
                });
              },
              itemBuilder: (context, index) {
                final media = widget.mediaList[index];
                return _buildMediaPage(media, gallery.videoAutoplay);
              },
            ),
            if (_showOverlay) ...[
              _buildTopBar(theme),
              _buildBottomBar(theme),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMediaPage(MediaItem media, bool autoplay) {
    if (media.type == MediaType.video) {
      return GestureDetector(
        onTap: () => setState(() => _showOverlay = !_showOverlay),
        child: Center(
          child: FutureBuilder<File?>(
            future: _getVideoFile(media.id),
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data == null) {
                return const Center(
                  child: CircularProgressIndicator(color: GlassColors.accentCyan),
                );
              }
              return VideoPlayerWidget(
                filePath: snapshot.data!.path,
                autoplay: autoplay,
              );
            },
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => setState(() => _showOverlay = !_showOverlay),
      onDoubleTap: () {
        setState(() {
          _scale = _scale > 1.0 ? 1.0 : 2.5;
        });
      },
      child: InteractiveViewer(
        minScale: 0.5,
        maxScale: 5.0,
        child: Center(
          child: CachedAssetImage(
            assetId: media.id,
            width: 1024,
            height: 1024,
            quality: 90,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Future<File?> _getVideoFile(String id) async {
    if (id.startsWith('disk:')) {
      final f = File(id.substring('disk:'.length));
      return await f.exists() ? f : null;
    }
    // Native MediaStore id: copy to a temp file so the video player can
    // operate on a real path.  AssetEntity.fromId uses photo_manager ids,
    // which are different from raw MediaStore _IDs.
    final uri = await NativeMediaService.getFileUri(id, isVideo: true);
    if (uri != null) {
      final tempFile = File('${Directory.systemTemp.path}/zenith_video_$id.mp4');
      final ok = await NativeMediaService.copyToTempFile(id, tempFile.path, isVideo: true);
      if (ok && await tempFile.exists()) {
        _tempVideoFile = tempFile;
        return tempFile;
      }
    }
    return null;
  }

  Widget _buildTopBar(ZenithThemeColors theme) {
    final media = widget.mediaList[_currentIndex];
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 8,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(LucideIcons.x, size: 22, color: Colors.white),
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
                  Text(
                    '${_currentIndex + 1} / ${widget.mediaList.length}',
                    style: GlassTextStyles.bodySmall.copyWith(
                      color: Colors.white54,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  Widget _buildBottomBar(ZenithThemeColors theme) {
    final media = widget.mediaList[_currentIndex];
    final gallery = context.read<GalleryProvider>();

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).padding.bottom + 12,
          top: 12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _viewerAction(
              media.isFavorite ? LucideIcons.heart : LucideIcons.heart,
              media.isFavorite ? GlassColors.accentPink : Colors.white,
              'Favorite',
              () {
                gallery.toggleFavorite(media.id);
                setState(() {});
              },
            ),
            _viewerAction(LucideIcons.share2, Colors.white, 'Share', () {}),
            _viewerAction(LucideIcons.info, Colors.white, 'Info', () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MediaInfoScreen(media: media),
                ),
              );
            }),
            _viewerAction(LucideIcons.slidersHorizontal, Colors.white, 'Edit', () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EditScreen(media: media),
                ),
              );
            }),
            _viewerAction(
              gallery.hiddenIds.contains(media.id) ? LucideIcons.eye : LucideIcons.eyeOff,
              gallery.hiddenIds.contains(media.id) ? GlassColors.accentCyan : Colors.white,
              gallery.hiddenIds.contains(media.id) ? 'Unhide' : 'Hide',
              () {
                if (gallery.hiddenIds.contains(media.id)) {
                  gallery.unhideMedia(media.id);
                } else {
                  gallery.hideMedia(media.id);
                }
                setState(() {});
              },
            ),
            _viewerAction(LucideIcons.trash2, GlassColors.accentPink, 'Delete', () {
              _showDeleteConfirm(media, theme);
            }),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  Widget _viewerAction(IconData icon, Color color, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 4),
          Text(label, style: GlassTextStyles.bodySmall.copyWith(fontSize: 9, color: color)),
        ],
      ),
    );
  }

  void _showDeleteConfirm(MediaItem media, ZenithThemeColors theme) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text('Delete?', style: GlassTextStyles.titleSmall.copyWith(color: GlassColors.accentPink)),
        content: Text(
          'This will permanently delete "${media.name}"',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('CANCEL', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted)),
          ),
          TextButton(
            onPressed: () {
              context.read<GalleryProvider>().deleteSelected();
              Navigator.pop(context);
              if (widget.mediaList.length == 1) {
                Navigator.pop(context);
              }
            },
            child: Text('DELETE', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.accentPink)),
          ),
        ],
      ),
    );
  }
}
