import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/album.dart';
import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/media_grid_item.dart';
import 'viewer_screen.dart';

class AlbumMediaScreen extends StatefulWidget {
  final Album album;

  const AlbumMediaScreen({super.key, required this.album});

  @override
  State<AlbumMediaScreen> createState() => _AlbumMediaScreenState();
}

class _AlbumMediaScreenState extends State<AlbumMediaScreen> {
  List<MediaItem>? _items;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final gallery = context.read<GalleryProvider>();
      final items = await gallery.getAlbumMedia(widget.album);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final gallery = context.watch<GalleryProvider>();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 520
            ? 520.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildHeader(theme),
                    Expanded(child: _buildBody(theme, gallery)),
                  ],
                ),
              ),
              floatingActionButton: !widget.album.isAuto
                  ? FloatingActionButton(
                      backgroundColor: theme.primary,
                      child: const Icon(LucideIcons.plus, color: Colors.white),
                      onPressed: () => _showAddPicker(theme, gallery),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }

  void _showAddPicker(ZenithThemeColors theme, GalleryProvider gallery) {
    final selected = <String>{};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSt) => Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: GlassColors.backgroundCard,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    children: [
                      Icon(LucideIcons.folderPlus, color: theme.secondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Add to ${widget.album.name}',
                          style: GlassTextStyles.titleSmall.copyWith(
                            color: theme.secondary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          if (selected.isNotEmpty) {
                            await gallery.addItemsToAlbum(
                              widget.album.id,
                              selected.toList(),
                            );
                            _load();
                          }
                        },
                        child: Text(
                          'ADD (${selected.length})',
                          style: GlassTextStyles.bodySmall.copyWith(
                            color: theme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                        ),
                    itemCount: gallery.allMedia.length,
                    itemBuilder: (c, i) {
                      final m = gallery.allMedia[i];
                      final sel = selected.contains(m.id);
                      return GestureDetector(
                        onTap: () => setSt(
                          () =>
                              sel ? selected.remove(m.id) : selected.add(m.id),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            IgnorePointer(
                              child: MediaGridItem(media: m, onTap: () {}),
                            ),
                            if (sel)
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: theme.primary.withValues(alpha: 0.35),
                                  border: Border.all(
                                    color: theme.primary,
                                    width: 2,
                                  ),
                                ),
                                child: const Center(
                                  child: Icon(
                                    LucideIcons.check,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme) {
    final count = _items?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 12),
          Icon(LucideIcons.folder, size: 20, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.album.name.toUpperCase(),
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.5,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$count ITEMS',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildBody(ZenithThemeColors theme, GalleryProvider gallery) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: theme.secondary,
          strokeWidth: 1.5,
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Text(
          'Error: $_error',
          style: GlassTextStyles.bodyMedium.copyWith(
            color: GlassColors.accentPink,
          ),
        ),
      );
    }
    final items = _items ?? [];
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.imageOff,
              size: 48,
              color: GlassColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text('NO MEDIA', style: GlassTextStyles.titleSmall),
          ],
        ),
      );
    }
    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: gallery.gridCrossAxisCount,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 1,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        return MediaGridItem(
          media: items[index],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    ViewerScreen(mediaList: items, initialIndex: index),
              ),
            );
          },
        );
      },
    );
  }
}
