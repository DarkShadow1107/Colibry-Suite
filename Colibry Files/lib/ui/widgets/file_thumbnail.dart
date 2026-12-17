import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/file_item.dart';

/// A deliberately small thumbnail used by the browser list/grid.
///
/// Images are decoded at the displayed size so a directory with many large
/// photos does not allocate full-resolution bitmaps for every row.
class FileThumbnail extends StatelessWidget {
  final FileItem file;
  final double size;
  final double radius;

  const FileThumbnail({
    super.key,
    required this.file,
    required this.size,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = _iconBox();
    final isRasterImage =
        file.typeCategory == FileCategory.image && file.extension != '.svg';
    if (!isRasterImage) return fallback;

    final cacheSize = (size * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(48, 512)
        .toInt();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.file(
        File(file.path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cacheSize,
        cacheHeight: cacheSize,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }

  Widget _iconBox() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: file.iconColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(file.icon, size: size * 0.5, color: file.iconColor),
    );
  }
}
