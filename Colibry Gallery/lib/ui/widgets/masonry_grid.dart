import 'package:flutter/rendering.dart';

import '../../models/media_item.dart';

/// Variable-ratio grid delegate used by timeline-style views.
///
/// Square gallery browsing gets a fast path backed by Flutter's regular grid
/// layout. That avoids allocating a geometry object for every media item on
/// every layout pass, while preserving masonry behavior for mixed formats.
class MasonryGridDelegate extends SliverGridDelegate {
  final int crossAxisCount;
  final double mainAxisSpacing;
  final double crossAxisSpacing;
  final List<double> aspectRatios;

  const MasonryGridDelegate({
    required this.crossAxisCount,
    required this.aspectRatios,
    this.mainAxisSpacing = 4,
    this.crossAxisSpacing = 4,
  }) : assert(crossAxisCount > 0);

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final usable =
        constraints.crossAxisExtent - crossAxisSpacing * (crossAxisCount - 1);
    final cellWidth = usable / crossAxisCount;
    final uniform =
        aspectRatios.isNotEmpty &&
        aspectRatios.every(
          (ratio) => (ratio - aspectRatios.first).abs() < 0.0001,
        );

    if (uniform) {
      final ratio = aspectRatios.first > 0 ? aspectRatios.first : 1.0;
      final childHeight = cellWidth / ratio;
      return SliverGridRegularTileLayout(
        crossAxisCount: crossAxisCount,
        mainAxisStride: childHeight + mainAxisSpacing,
        crossAxisStride: cellWidth + crossAxisSpacing,
        childMainAxisExtent: childHeight,
        childCrossAxisExtent: cellWidth,
        reverseCrossAxis: false,
      );
    }

    return _MasonryLayout(
      crossAxisCount: crossAxisCount,
      cellWidth: cellWidth,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
      aspectRatios: aspectRatios,
    );
  }

  @override
  bool shouldRelayout(covariant MasonryGridDelegate old) {
    if (old.crossAxisCount != crossAxisCount ||
        old.crossAxisSpacing != crossAxisSpacing ||
        old.mainAxisSpacing != mainAxisSpacing ||
        old.aspectRatios.length != aspectRatios.length) {
      return true;
    }
    for (var i = 0; i < aspectRatios.length; i++) {
      if (old.aspectRatios[i] != aspectRatios[i]) return true;
    }
    return false;
  }
}

class _TileGeometry {
  final double dx;
  final double dy;
  final double w;
  final double h;

  const _TileGeometry(this.dx, this.dy, this.w, this.h);
}

class _MasonryLayout extends SliverGridLayout {
  final int crossAxisCount;
  final double cellWidth;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final List<double> aspectRatios;

  late final List<_TileGeometry> _geometries;
  late final List<int> _sortedByOffset;
  late final double _maxScrollOffset;

  _MasonryLayout({
    required this.crossAxisCount,
    required this.cellWidth,
    required this.crossAxisSpacing,
    required this.mainAxisSpacing,
    required this.aspectRatios,
  }) {
    _compute();
  }

  void _compute() {
    final columnHeights = List<double>.filled(crossAxisCount, 0.0);
    _geometries = [];
    for (var i = 0; i < aspectRatios.length; i++) {
      var shortest = 0;
      for (var c = 1; c < crossAxisCount; c++) {
        if (columnHeights[c] < columnHeights[shortest]) shortest = c;
      }
      final ratio = aspectRatios[i] > 0 ? aspectRatios[i] : 1.0;
      final height = cellWidth / ratio;
      final dx = shortest * (cellWidth + crossAxisSpacing);
      final dy = columnHeights[shortest];
      _geometries.add(_TileGeometry(dx, dy, cellWidth, height));
      columnHeights[shortest] = dy + height + mainAxisSpacing;
    }
    _sortedByOffset = List<int>.generate(_geometries.length, (i) => i)
      ..sort((a, b) => _geometries[a].dy.compareTo(_geometries[b].dy));
    var max = 0.0;
    for (final height in columnHeights) {
      if (height > max) max = height;
    }
    _maxScrollOffset = max == 0 ? 0.0 : max - mainAxisSpacing;
  }

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final geometry = _geometries[index];
    return SliverGridGeometry(
      scrollOffset: geometry.dy,
      crossAxisOffset: geometry.dx,
      mainAxisExtent: geometry.h,
      crossAxisExtent: geometry.w,
    );
  }

  (int, int) _visibleIndexBounds(double top, double bottom) {
    if (_sortedByOffset.isEmpty) return (0, -1);

    var low = 0;
    var high = _sortedByOffset.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      final geometry = _geometries[_sortedByOffset[mid]];
      if (geometry.dy + geometry.h <= top) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    final start = low;

    low = 0;
    high = _sortedByOffset.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      final geometry = _geometries[_sortedByOffset[mid]];
      if (geometry.dy >= bottom) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    final end = low - 1;
    if (start > end) return (0, -1);

    var minIndex = _geometries.length;
    var maxIndex = -1;
    for (var position = start; position <= end; position++) {
      final index = _sortedByOffset[position];
      if (index < minIndex) minIndex = index;
      if (index > maxIndex) maxIndex = index;
    }
    return (minIndex, maxIndex);
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) {
    final (minIndex, _) = _visibleIndexBounds(scrollOffset, double.infinity);
    return minIndex.clamp(0, _geometries.length - 1);
  }

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) {
    final (_, maxIndex) = _visibleIndexBounds(
      double.negativeInfinity,
      scrollOffset,
    );
    return maxIndex.clamp(0, _geometries.length - 1);
  }

  @override
  double computeMaxScrollOffset(int childCount) => _maxScrollOffset;
}

List<double> mediaAspectRatios(List<MediaItem> media) {
  return media.map((item) {
    if (item.width > 0 && item.height > 0) return item.width / item.height;
    return 1.0;
  }).toList();
}
